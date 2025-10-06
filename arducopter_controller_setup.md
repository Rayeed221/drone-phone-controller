# ArduCopter Android Controller Setup Guide

## Prerequisites
- Android device with Termux and Termux-API installed
- ArduCopter drone with MAVLink telemetry capability
- Basic knowledge of drone operation and safety

## Step 1: Install Required Packages in Termux

```bash
# Update packages
pkg update && pkg upgrade

# Install required packages
pkg install nodejs python git

# Install Python MAVLink library
pip install pymavlink

# Install Node.js packages for web server
npm install -g express socket.io cors
```

## Step 2: Set up the Web Server

Create the main server file in Termux:

```bash
mkdir ~/drone_controller
cd ~/drone_controller
```

## Step 3: Configure MAVLink Connection

The setup supports multiple connection types:
- **Serial USB**: Connect drone via USB OTG cable
- **UDP**: Connect via WiFi telemetry module
- **TCP**: Connect via WiFi or network bridge

## Step 4: Launch the Controller

```bash
cd ~/drone_controller
python3 mavlink_server.py
```

Then in another Termux session:
```bash
cd ~/drone_controller
node web_server.js
```

## Step 5: Access the Controller

1. Open Chrome on your Android device
2. Navigate to: `http://localhost:8080`
3. The joystick interface will load

## Connection Methods

### USB Connection (Recommended)
- Connect drone to Android via USB OTG cable
- Device will appear as `/dev/ttyUSB0` or similar
- Most reliable connection method

### WiFi UDP Connection
- Use ESP32 or similar WiFi telemetry module
- Configure drone to send MAVLink over UDP
- Set target IP to your Android device's IP

### Network Bridge
- Connect both Android and drone to same WiFi network
- Use TCP connection for communication

## Safety Features

The controller includes:
- **Arming safety checks**: Prevents accidental arming
- **Failsafe modes**: RTL (Return to Launch) button
- **Connection monitoring**: Shows connection status
- **Battery monitoring**: Displays voltage and percentage
- **GPS status**: Shows satellite count and fix status

## Controls

- **Left stick**: Throttle (up/down) and Yaw (left/right)
- **Right stick**: Pitch (up/down) and Roll (left/right)
- **Mode buttons**: Stabilize, AltHold, Loiter, RTL
- **Arm/Disarm**: Toggle motor arming
- **Emergency stop**: Immediate disarm

## Troubleshooting

### Connection Issues
- Check USB OTG cable and connections
- Verify MAVLink output is enabled on flight controller
- Check baud rate settings (default: 57600)
- Ensure Android has permission to access USB devices

### Performance Issues
- Close unnecessary apps to free memory
- Use airplane mode with WiFi only for better performance
- Reduce web interface update frequency if needed

### MAVLink Issues
- Verify flight controller firmware supports MAVLink v2
- Check parameter settings: SERIAL1_PROTOCOL = 2
- Ensure telemetry is configured on correct UART

## Advanced Configuration

### Custom Flight Modes
Edit the flight modes array in the web interface to match your setup:
```javascript
const flightModes = ['STABILIZE', 'ACRO', 'ALT_HOLD', 'AUTO', 'GUIDED', 'LOITER', 'RTL', 'CIRCLE', 'LAND'];
```

### Sensor Integration
Use Termux-API to access phone sensors:
```bash
# Install termux-api if not already installed
pkg install termux-api

# Access sensors
termux-sensor -s accelerometer
termux-location
```

## Legal and Safety Considerations

⚠️ **IMPORTANT SAFETY WARNINGS**:
- Always maintain visual line of sight with your drone
- Follow local regulations and airspace restrictions
- Test thoroughly in a safe, open area
- Have a traditional RC controller as backup
- Never fly over people or property
- Check battery levels before flight
- Understand your drone's failsafe settings

## File Structure
```
~/drone_controller/
├── mavlink_server.py      # MAVLink communication handler
├── web_server.js          # Express web server
├── public/
│   ├── index.html         # Joystick interface
│   ├── joystick.js        # Joystick controls
│   └── style.css          # Interface styling
└── config.json            # Configuration settings
```