# ArduCopter Android Controller

This project provides a web-based controller for ArduCopter drones, designed to run on an Android device using Termux. It features a joystick interface for manual control, telemetry display, and various safety features.

## Features

*   **Web-Based Control:** Control your drone from a web browser on your Android device.
*   **Joystick Interface:** Virtual joysticks for throttle, yaw, pitch, and roll control.
*   **Real-Time Telemetry:** View critical flight data such as battery voltage, altitude, and GPS status.
*   **Multiple Connection Methods:** Supports USB, UDP, and TCP connections to your drone's flight controller.
*   **Safety Features:** Includes arming checks, failsafe modes, and an emergency stop button.
*   **Customizable Flight Modes:** Easily switch between flight modes like Stabilize, Loiter, and RTL.

## File Structure

```
├── arducopter_controller_setup.md
├── joystick_interface.html
├── mavlink_server.py
├── startup_script.sh
├── web_server.js
├── env/
└── README.md
```

*   `arducopter_controller_setup.md`: Detailed setup guide for the ArduCopter controller.
*   `joystick_interface.html`: The main web-based joystick interface.
*   `mavlink_server.py`: Python server to handle MAVLink communication with the drone.
*   `startup_script.sh`: A script to automate the startup of the servers.
*   `web_server.js`: Node.js server to serve the web interface and handle API requests.
*   `env/`: Python virtual environment.
*   `README.md`: This file.

## Prerequisites

*   An Android device with [Termux](https://termux.com/) and [Termux:API](https://wiki.termux.com/wiki/Termux:API) installed.
*   An ArduCopter-based drone with MAVLink telemetry.
*   A USB OTG cable to connect the drone to your Android device (for USB connection).
*   Basic knowledge of drone operation and safety procedures.

## Setup

1.  **Clone the repository:**
    ```bash
    git clone https://github.com/your-username/arducopter-android-controller.git
    cd arducopter-android-controller
    ```

2.  **Run the startup script:**
    This will install the required dependencies and set up the environment.
    ```bash
    bash startup_script.sh
    ```

## Usage

1.  **Start the servers:**
    ```bash
    bash startup_script.sh start
    ```
    This will start both the `mavlink_server.py` and the `web_server.js`.

2.  **Connect to the controller:**
    Open a web browser on your Android device and navigate to `http://localhost:8080`.

3.  **Connect to the drone:**
    *   Enter the connection string for your drone (e.g., `/dev/ttyUSB0` for USB).
    *   Set the baud rate (default is 57600).
    *   Click the "CONNECT" button.

4.  **Fly safely!**

## Safety

*   **Always maintain a visual line of sight with your drone.**
*   **Fly in a safe, open area, away from people and property.**
*   **Always have a traditional RC controller as a backup.**
*   **Understand your drone's failsafe settings.**
*   **Follow all local regulations and airspace restrictions.**

## Troubleshooting

*   **Connection Issues:**
    *   Check your USB OTG cable and connections.
    *   Ensure MAVLink output is enabled on your flight controller.
    *   Verify the baud rate settings.
    *   Make sure Termux has permission to access USB devices.

*   **Performance Issues:**
    *   Close unnecessary apps to free up memory.
    *   Use airplane mode with Wi-Fi enabled for better performance.

## Contributing

Contributions are welcome! Please feel free to submit a pull request or open an issue.

## License

This project is licensed under the MIT License. See the `LICENSE` file for details.
