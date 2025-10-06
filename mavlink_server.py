#!/usr/bin/env python3
"""
MAVLink Server for ArduCopter Android Controller
Handles communication between web interface and drone
"""

import asyncio
import websockets
import json
import time
from pymavlink import mavutil
import threading
import logging

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

class DroneController:
    def __init__(self):
        self.connection = None
        self.armed = False
        self.mode = "STABILIZE"
        self.battery_voltage = 0.0
        self.battery_percent = 0
        self.gps_satellites = 0
        self.gps_fix_type = 0
        self.altitude = 0.0
        self.connected_clients = set()
        
        # Control channels (1000-2000 PWM values)
        self.channels = {
            'roll': 1500,      # Channel 1
            'pitch': 1500,     # Channel 2  
            'throttle': 1000,  # Channel 3
            'yaw': 1500,       # Channel 4
        }
        
    def connect_to_drone(self, connection_string="/dev/ttyUSB0", baudrate=57600):
        """Connect to the drone via MAVLink"""
        try:
            logger.info(f"Connecting to drone at {connection_string}:{baudrate}")
            self.connection = mavutil.mavlink_connection(
                connection_string, 
                baud=baudrate,
                source_system=255,
                source_component=0
            )
            
            # Wait for heartbeat
            logger.info("Waiting for heartbeat...")
            self.connection.wait_heartbeat()
            logger.info(f"Heartbeat from system {self.connection.target_system}")
            
            # Request data streams
            self.request_data_streams()
            
            # Start telemetry thread
            threading.Thread(target=self.telemetry_loop, daemon=True).start()
            
            return True
            
        except Exception as e:
            logger.error(f"Failed to connect to drone: {e}")
            return False
    
    def request_data_streams(self):
        """Request telemetry data streams from drone"""
        if not self.connection:
            return
            
        # Request attitude, GPS, battery, and RC channels data
        data_streams = [
            (mavutil.mavlink.MAV_DATA_STREAM_EXTENDED_STATUS, 1),
            (mavutil.mavlink.MAV_DATA_STREAM_POSITION, 1),
            (mavutil.mavlink.MAV_DATA_STREAM_EXTRA1, 1),
            (mavutil.mavlink.MAV_DATA_STREAM_EXTRA2, 1),
            (mavutil.mavlink.MAV_DATA_STREAM_RAW_SENSORS, 1),
        ]
        
        for stream_id, rate in data_streams:
            self.connection.mav.request_data_stream_send(
                self.connection.target_system,
                self.connection.target_component,
                stream_id,
                rate,
                1  # start_stop
            )
    
    def telemetry_loop(self):
        """Background thread to process telemetry data"""
        while True:
            try:
                if not self.connection:
                    time.sleep(0.1)
                    continue
                    
                msg = self.connection.recv_match(blocking=False)
                if msg:
                    self.process_mavlink_message(msg)
                    
                time.sleep(0.01)  # 100Hz loop
                
            except Exception as e:
                logger.error(f"Telemetry loop error: {e}")
                time.sleep(1)
    
    def process_mavlink_message(self, msg):
        """Process incoming MAVLink messages"""
        msg_type = msg.get_type()
        
        if msg_type == 'HEARTBEAT':
            self.armed = bool(msg.base_mode & mavutil.mavlink.MAV_MODE_FLAG_SAFETY_ARMED)
            # Convert mode number to string
            mode_mapping = {
                0: 'STABILIZE', 1: 'ACRO', 2: 'ALT_HOLD', 3: 'AUTO',
                4: 'GUIDED', 5: 'LOITER', 6: 'RTL', 7: 'CIRCLE',
                8: 'POSITION', 9: 'LAND', 10: 'OF_LOITER', 11: 'DRIFT'
            }
            self.mode = mode_mapping.get(msg.custom_mode, f"MODE_{msg.custom_mode}")
            
        elif msg_type == 'SYS_STATUS':
            self.battery_voltage = msg.voltage_battery / 1000.0  # mV to V
            self.battery_percent = msg.battery_remaining
            
        elif msg_type == 'GPS_RAW_INT':
            self.gps_satellites = msg.satellites_visible
            self.gps_fix_type = msg.fix_type
            self.altitude = msg.alt / 1000.0  # mm to m
            
        # Broadcast updated telemetry to all connected clients
        self.broadcast_telemetry()
    
    def broadcast_telemetry(self):
        """Send telemetry data to all connected web clients"""
        if not self.connected_clients:
            return
            
        telemetry_data = {
            'type': 'telemetry',
            'armed': self.armed,
            'mode': self.mode,
            'battery_voltage': round(self.battery_voltage, 2),
            'battery_percent': self.battery_percent,
            'gps_satellites': self.gps_satellites,
            'gps_fix_type': self.gps_fix_type,
            'altitude': round(self.altitude, 2),
            'connected': self.connection is not None
        }
        
        # Send to all connected clients (asyncio safe)
        for client in self.connected_clients.copy():
            try:
                asyncio.create_task(client.send(json.dumps(telemetry_data)))
            except:
                self.connected_clients.discard(client)
    
    def set_rc_channels(self, roll, pitch, throttle, yaw):
        """Send RC override commands to drone"""
        if not self.connection:
            return False
            
        # Constrain values to valid PWM range
        roll = max(1000, min(2000, int(roll)))
        pitch = max(1000, min(2000, int(pitch)))
        throttle = max(1000, min(2000, int(throttle)))
        yaw = max(1000, min(2000, int(yaw)))
        
        self.channels.update({
            'roll': roll,
            'pitch': pitch, 
            'throttle': throttle,
            'yaw': yaw
        })
        
        try:
            self.connection.mav.rc_channels_override_send(
                self.connection.target_system,
                self.connection.target_component,
                roll,    # Channel 1
                pitch,   # Channel 2
                throttle, # Channel 3
                yaw,     # Channel 4
                0, 0, 0, 0  # Channels 5-8 (unused)
            )
            return True
        except Exception as e:
            logger.error(f"Failed to send RC override: {e}")
            return False
    
    def arm_disarm(self, arm=True):
        """Arm or disarm the drone"""
        if not self.connection:
            return False
            
        try:
            self.connection.mav.command_long_send(
                self.connection.target_system,
                self.connection.target_component,
                mavutil.mavlink.MAV_CMD_COMPONENT_ARM_DISARM,
                0,  # confirmation
                1 if arm else 0,  # param1: arm/disarm
                0, 0, 0, 0, 0, 0  # param2-7 (unused)
            )
            logger.info(f"{'Arming' if arm else 'Disarming'} drone")
            return True
        except Exception as e:
            logger.error(f"Failed to {'arm' if arm else 'disarm'}: {e}")
            return False
    
    def set_mode(self, mode_name):
        """Change flight mode"""
        if not self.connection:
            return False
            
        mode_mapping = {
            'STABILIZE': 0, 'ACRO': 1, 'ALT_HOLD': 2, 'AUTO': 3,
            'GUIDED': 4, 'LOITER': 5, 'RTL': 6, 'CIRCLE': 7,
            'POSITION': 8, 'LAND': 9, 'OF_LOITER': 10, 'DRIFT': 11
        }
        
        if mode_name not in mode_mapping:
            logger.error(f"Unknown mode: {mode_name}")
            return False
            
        try:
            custom_mode = mode_mapping[mode_name]
            self.connection.mav.set_mode_send(
                self.connection.target_system,
                mavutil.mavlink.MAV_MODE_FLAG_CUSTOM_MODE_ENABLED,
                custom_mode
            )
            logger.info(f"Setting mode to {mode_name}")
            return True
        except Exception as e:
            logger.error(f"Failed to set mode {mode_name}: {e}")
            return False

# Global drone controller instance
drone = DroneController()

async def websocket_handler(websocket, path):
    """Handle WebSocket connections from the web interface"""
    logger.info(f"New WebSocket connection from {websocket.remote_address}")
    drone.connected_clients.add(websocket)
    
    try:
        async for message in websocket:
            try:
                data = json.loads(message)
                await handle_command(data)
            except json.JSONDecodeError:
                logger.error(f"Invalid JSON received: {message}")
            except Exception as e:
                logger.error(f"Error handling command: {e}")
                
    except websockets.exceptions.ConnectionClosed:
        logger.info("WebSocket connection closed")
    finally:
        drone.connected_clients.discard(websocket)

async def handle_command(data):
    """Process commands from the web interface"""
    command = data.get('command')
    
    if command == 'rc_override':
        drone.set_rc_channels(
            data.get('roll', 1500),
            data.get('pitch', 1500), 
            data.get('throttle', 1000),
            data.get('yaw', 1500)
        )
        
    elif command == 'arm':
        drone.arm_disarm(True)
        
    elif command == 'disarm':
        drone.arm_disarm(False)
        
    elif command == 'set_mode':
        mode = data.get('mode')
        if mode:
            drone.set_mode(mode)
            
    elif command == 'connect':
        connection_string = data.get('connection', '/dev/ttyUSB0')
        baudrate = data.get('baudrate', 57600)
        success = drone.connect_to_drone(connection_string, baudrate)
        
        # Send connection result back to client
        response = {
            'type': 'connection_result',
            'success': success,
            'message': 'Connected successfully' if success else 'Connection failed'
        }
        
        # Broadcast to all clients
        for client in drone.connected_clients.copy():
            try:
                await client.send(json.dumps(response))
            except:
                drone.connected_clients.discard(client)

def main():
    """Main entry point"""
    logger.info("Starting MAVLink WebSocket server on port 8765")
    
    # Try to auto-connect to common drone connection points
    connection_attempts = [
        ('/dev/ttyUSB0', 57600),
        ('/dev/ttyACM0', 57600),
        ('udp:127.0.0.1:14550', None),
        ('tcp:127.0.0.1:5760', None)
    ]
    
    for conn_str, baud in connection_attempts:
        logger.info(f"Attempting connection to {conn_str}")
        if baud:
            success = drone.connect_to_drone(conn_str, baud)
        else:
            success = drone.connect_to_drone(conn_str)
            
        if success:
            logger.info(f"Successfully connected to {conn_str}")
            break
    else:
        logger.warning("Could not auto-connect to drone. Manual connection required.")
    
    # Start WebSocket server
    start_server = websockets.serve(websocket_handler, "localhost", 8765)
    
    logger.info("MAVLink server ready. Connect your web interface to ws://localhost:8765")
    asyncio.get_event_loop().run_until_complete(start_server)
    asyncio.get_event_loop().run_forever()

if __name__ == "__main__":
    main()