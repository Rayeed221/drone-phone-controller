#!/bin/bash

# ArduCopter Android Controller Startup Script
# This script sets up and launches the drone controller system

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
CONTROLLER_DIR="$HOME/drone_controller"
MAVLINK_PORT=8765
WEB_PORT=8080
DEFAULT_CONNECTION="/dev/ttyUSB0"
DEFAULT_BAUDRATE=57600

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if a command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to check if a port is in use
port_in_use() {
    netstat -tuln 2>/dev/null | grep -q ":$1 " || ss -tuln 2>/dev/null | grep -q ":$1 "
}

# Function to kill processes on specific ports
kill_port_processes() {
    local port=$1
    local pids=$(lsof -ti:$port 2>/dev/null || true)
    if [ -n "$pids" ]; then
        print_warning "Killing existing processes on port $port"
        kill $pids 2>/dev/null || true
        sleep 2
    fi
}

# Function to setup the controller directory
setup_controller_directory() {
    print_status "Setting up controller directory..."
    
    if [ ! -d "$CONTROLLER_DIR" ]; then
        mkdir -p "$CONTROLLER_DIR"
        print_success "Created directory: $CONTROLLER_DIR"
    fi
    
    cd "$CONTROLLER_DIR"
    
    # Create public directory for web files
    if [ ! -d "public" ]; then
        mkdir -p public
        print_success "Created public directory"
    fi
    
    # Create package.json if it doesn't exist
    if [ ! -f "package.json" ]; then
        cat > package.json << 'EOF'
{
  "name": "arducopter-controller",
  "version": "1.0.0",
  "description": "ArduCopter Android Controller",
  "main": "web_server.js",
  "scripts": {
    "start": "node web_server.js",
    "dev": "node web_server.js"
  },
  "dependencies": {
    "express": "^4.18.2",
    "socket.io": "^4.7.2",
    "cors": "^2.8.5"
  },
  "keywords": ["drone", "arducopter", "mavlink", "controller"],
  "author": "Drone Controller",
  "license": "MIT"
}
EOF
        print_success "Created package.json"
    fi
}

# Function to check and install dependencies
check_dependencies() {
    print_status "Checking dependencies..."
    
    # Check Python
    if ! command_exists python3; then
        print_error "Python3 is not installed. Please install it first:"
        print_error "pkg install python"
        exit 1
    fi
    
    # Check Node.js
    if ! command_exists node; then
        print_error "Node.js is not installed. Please install it first:"
        print_error "pkg install nodejs"
        exit 1
    fi
    
    # Check pip
    if ! command_exists pip || ! command_exists pip3; then
        print_warning "pip not found, installing..."
        python3 -m ensurepip --upgrade 2>/dev/null || {
            print_error "Failed to install pip. Please install manually."
            exit 1
        }
    fi
    
    # Install Python dependencies
    print_status "Installing Python dependencies..."
    pip3 install pymavlink --quiet || {
        print_warning "Failed to install pymavlink via pip3, trying pip..."
        pip install pymavlink --quiet || {
            print_error "Failed to install pymavlink. Please install manually:"
            print_error "pip install pymavlink"
            exit 1
        }
    }
    
    # Install Node.js dependencies
    if [ -f "package.json" ]; then
        print_status "Installing Node.js dependencies..."
        npm install --silent || {
            print_warning "npm install failed, installing packages individually..."
            npm install express socket.io cors --silent || {
                print_error "Failed to install Node.js dependencies"
                exit 1
            }
        }
    fi
    
    print_success "All dependencies installed"
}

# Function to check USB permissions and devices
check_usb_devices() {
    print_status "Checking USB devices..."
    
    # Check for common serial devices
    local devices=("/dev/ttyUSB0" "/dev/ttyUSB1" "/dev/ttyACM0" "/dev/ttyACM1")
    local found_devices=()
    
    for device in "${devices[@]}"; do
        if [ -e "$device" ]; then
            if [ -r "$device" ] && [ -w "$device" ]; then
                found_devices+=("$device")
                print_success "Found accessible device: $device"
            else
                print_warning "Found device but no permissions: $device"
                print_warning "Try: chmod 666 $device"
            fi
        fi
    done
    
    if [ ${#found_devices[@]} -eq 0 ]; then
        print_warning "No USB serial devices found"
        print_warning "Make sure your drone is connected via USB OTG cable"
        print_warning "You can also use UDP or TCP connections"
    fi
    
    # Show USB device information
    if command_exists lsusb; then
        print_status "Connected USB devices:"
        lsusb | grep -E "(Serial|UART|CP210|CH340|FTDI)" || print_warning "No obvious serial devices found via lsusb"
    fi
}

# Function to create systemd-style service files (for advanced users)
create_service_files() {
    print_status "Creating service files..."
    
    # Create MAVLink service script
    cat > start_mavlink.sh << 'EOF'
#!/bin/bash
cd ~/drone_controller
python3 mavlink_server.py
EOF
    chmod +x start_mavlink.sh
    
    # Create Web server service script  
    cat > start_web.sh << 'EOF'
#!/bin/bash
cd ~/drone_controller
node web_server.js
EOF
    chmod +x start_web.sh
    
    # Create combined startup script
    cat > start_all.sh << 'EOF'
#!/bin/bash
cd ~/drone_controller

# Start MAVLink server in background
echo "Starting MAVLink server..."
python3 mavlink_server.py &
MAVLINK_PID=$!

# Wait a moment for MAVLink server to start
sleep 3

# Start web server in background
echo "Starting web server..."
node web_server.js &
WEB_PID=$!

# Create PID file for cleanup
echo "$MAVLINK_PID" > mavlink.pid
echo "$WEB_PID" > web.pid

echo "Both servers started!"
echo "MAVLink PID: $MAVLINK_PID"
echo "Web PID: $WEB_PID"
echo "Access controller at: http://localhost:8080"
echo "Press Ctrl+C to stop all services"

# Function to cleanup on exit
cleanup() {
    echo "Stopping services..."
    kill $MAVLINK_PID 2>/dev/null || true
    kill $WEB_PID 2>/dev/null || true
    rm -f mavlink.pid web.pid
    echo "Services stopped"
    exit 0
}

# Set trap for cleanup
trap cleanup SIGINT SIGTERM

# Wait for processes
wait
EOF
    chmod +x start_all.sh
    
    print_success "Service files created"
}

# Function to display startup information
show_startup_info() {
    print_success "ArduCopter Android Controller Setup Complete!"
    echo
    echo -e "${BLUE}📱 Quick Start Guide:${NC}"
    echo "1. Connect your drone via USB OTG cable"
    echo "2. Run the startup script: ./start_all.sh"
    echo "3. Open Chrome and go to: http://localhost:$WEB_PORT"
    echo "4. Test controls in a safe, open area"
    echo
    echo -e "${BLUE}🔧 Manual Startup:${NC}"
    echo "Terminal 1: python3 mavlink_server.py"
    echo "Terminal 2: node web_server.js"
    echo
    echo -e "${BLUE}🌐 Access URLs:${NC}"
    echo "Controller Interface: http://localhost:$WEB_PORT"
    echo "System API: http://localhost:$WEB_PORT/api/system"
    echo "Available Ports: http://localhost:$WEB_PORT/api/ports"
    echo
    echo -e "${BLUE}🔌 Connection Options:${NC}"
    echo "USB Serial: /dev/ttyUSB0 (most common)"
    echo "UDP: udp:127.0.0.1:14550"
    echo "TCP: tcp:127.0.0.1:5760"
    echo
    echo -e "${YELLOW}⚠️  Safety Reminders:${NC}"
    echo "- Always test in a safe, open area"
    echo "- Keep traditional RC controller as backup"
    echo "- Check local drone regulations"
    echo "- Never fly over people or property"
    echo "- Verify all connections before flight"
    echo
    echo -e "${GREEN}✅ Ready to fly safely!${NC}"
}

# Function to run system checks
run_system_checks() {
    print_status "Running system checks..."
    
    # Check available memory
    if command_exists free; then
        local mem_available=$(free -m | awk '/^Mem:/{print $7}')
        if [ "$mem_available" -lt 100 ]; then
            print_warning "Low available memory: ${mem_available}MB"
            print_warning "Consider closing other apps for better performance"
        fi
    fi
    
    # Check storage space
    local storage_available=$(df "$HOME" | awk 'NR==2{print $4}')
    if [ "$storage_available" -lt 100000 ]; then  # Less than ~100MB
        print_warning "Low storage space available"
    fi
    
    # Check if we're running in Termux
    if [ -n "$TERMUX_VERSION" ]; then
        print_success "Running in Termux environment"
        
        # Check if termux-api is available
        if command_exists termux-sensor; then
            print_success "Termux-API available for sensor access"
        else
            print_warning "Termux-API not found. Install with: pkg install termux-api"
        fi
    else
        print_warning "Not running in Termux - some features may not work"
    fi
}

# Main execution
main() {
    echo -e "${GREEN}"
    echo "╔══════════════════════════════════════════════════════════════╗"
    echo "║              ArduCopter Android Controller Setup             ║"
    echo "║                                                              ║"
    echo "║  This script will set up a web-based drone controller       ║"
    echo "║  for ArduCopter using your Android device with Termux       ║"
    echo "╚══════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
    echo
    
    # Kill existing processes on our ports
    kill_port_processes $MAVLINK_PORT
    kill_port_processes $WEB_PORT
    
    # Run setup steps
    run_system_checks
    setup_controller_directory
    check_dependencies
    check_usb_devices
    create_service_files
    
    # Copy the web interface file to public directory
    if [ ! -f "public/index.html" ]; then
        print_warning "Web interface file not found in public/"
        print_warning "Please copy the HTML file to: $CONTROLLER_DIR/public/index.html"
    fi
    
    show_startup_info
}

# Handle command line arguments
case "${1:-setup}" in
    "setup"|"install")
        main
        ;;
    "start")
        cd "$CONTROLLER_DIR" 2>/dev/null || {
            print_error "Controller directory not found. Run setup first."
            exit 1
        }
        exec ./start_all.sh
        ;;
    "stop")
        kill_port_processes $MAVLINK_PORT
        kill_port_processes $WEB_PORT
        print_success "Stopped all controller services"
        ;;
    "status")
        print_status "Checking service status..."
        if port_in_use $MAVLINK_PORT; then
            print_success "MAVLink server running on port $MAVLINK_PORT"
        else
            print_warning "MAVLink server not running"
        fi
        
        if port_in_use $WEB_PORT; then
            print_success "Web server running on port $WEB_PORT"
        else
            print_warning "Web server not running"
        fi
        ;;
    "help"|"-h"|"--help")
        echo "ArduCopter Android Controller"
        echo
        echo "Usage: $0 [command]"
        echo
        echo "Commands:"
        echo "  setup, install  - Set up the controller system (default)"
        echo "  start          - Start the controller services"
        echo "  stop           - Stop all controller services"
        echo "  status         - Check service status"
        echo "  help           - Show this help message"
        echo
        ;;
    *)
        print_error "Unknown command: $1"
        print_error "Use '$0 help' for available commands"
        exit 1
        ;;
esac