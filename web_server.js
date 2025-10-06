#!/usr/bin/env node
/**
 * Express Web Server for ArduCopter Android Controller
 * Serves the joystick interface and handles HTTP requests
 */

const express = require('express');
const http = require('http');
const path = require('path');
const fs = require('fs');

const app = express();
const server = http.createServer(app);
const PORT = process.env.PORT || 8080;

// Middleware
app.use(express.json());
app.use(express.static('public'));

// CORS headers for cross-origin requests
app.use((req, res, next) => {
    res.header('Access-Control-Allow-Origin', '*');
    res.header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
    res.header('Access-Control-Allow-Headers', 'Origin, X-Requested-With, Content-Type, Accept');
    if (req.method === 'OPTIONS') {
        res.sendStatus(200);
    } else {
        next();
    }
});

// Create public directory if it doesn't exist
const publicDir = path.join(__dirname, 'public');
if (!fs.existsSync(publicDir)) {
    fs.mkdirSync(publicDir);
    console.log('Created public directory');
}

// Route to serve the main controller interface
app.get('/', (req, res) => {
    res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

// API route for system information
app.get('/api/system', (req, res) => {
    res.json({
        platform: process.platform,
        arch: process.arch,
        nodeVersion: process.version,
        uptime: process.uptime(),
        memory: process.memoryUsage(),
        timestamp: new Date().toISOString()
    });
});

// API route for available serial ports (Termux specific)
app.get('/api/ports', (req, res) => {
    const { exec } = require('child_process');
    
    // Common Android/Termux serial device paths
    const commonPorts = [
        '/dev/ttyUSB0',
        '/dev/ttyUSB1', 
        '/dev/ttyACM0',
        '/dev/ttyACM1',
        '/dev/ttyS0',
        '/dev/ttyS1'
    ];
    
    const availablePorts = [];
    
    // Check which ports exist
    commonPorts.forEach(port => {
        try {
            if (fs.existsSync(port)) {
                const stats = fs.statSync(port);
                availablePorts.push({
                    path: port,
                    type: 'serial',
                    accessible: stats.isCharacterDevice()
                });
            }
        } catch (error) {
            // Port exists but may not be accessible
            availablePorts.push({
                path: port,
                type: 'serial', 
                accessible: false,
                error: error.message
            });
        }
    });
    
    // Add network options
    availablePorts.push(
        { path: 'udp:127.0.0.1:14550', type: 'udp', accessible: true },
        { path: 'tcp:127.0.0.1:5760', type: 'tcp', accessible: true }
    );
    
    res.json({
        ports: availablePorts,
        timestamp: new Date().toISOString()
    });
});

// API route for drone commands (proxy to MAVLink server)
app.post('/api/drone/:command', (req, res) => {
    const command = req.params.command;
    const data = req.body;
    
    // Log the command for debugging
    console.log(`Drone command: ${command}`, data);
    
    // In a real implementation, you might want to validate commands here
    // For now, we'll just acknowledge receipt
    res.json({
        success: true,
        command: command,
        data: data,
        timestamp: new Date().toISOString(),
        message: `Command ${command} received. Use WebSocket connection for real-time control.`
    });
});

// Health check endpoint
app.get('/health', (req, res) => {
    res.json({
        status: 'healthy',
        service: 'arducopter-controller',
        timestamp: new Date().toISOString()
    });
});

// Error handling middleware
app.use((error, req, res, next) => {
    console.error('Server error:', error);
    res.status(500).json({
        error: 'Internal Server Error',
        message: error.message,
        timestamp: new Date().toISOString()
    });
});

// 404 handler
app.use((req, res) => {
    res.status(404).json({
        error: 'Not Found',
        path: req.path,
        timestamp: new Date().toISOString()
    });
});

// Graceful shutdown handling
process.on('SIGINT', () => {
    console.log('\nReceived SIGINT. Gracefully shutting down...');
    server.close(() => {
        console.log('HTTP server closed.');
        process.exit(0);
    });
});

process.on('SIGTERM', () => {
    console.log('Received SIGTERM. Gracefully shutting down...');
    server.close(() => {
        console.log('HTTP server closed.');
        process.exit(0);
    });
});

// Start the server
server.listen(PORT, '0.0.0.0', () => {
    console.log(`🚁 ArduCopter Web Controller`);
    console.log(`📱 Server running on http://localhost:${PORT}`);
    console.log(`🌐 Access from browser: http://localhost:${PORT}`);
    console.log(`📡 MAVLink WebSocket should be running on ws://localhost:8765`);
    console.log(`⚠️  Make sure to start mavlink_server.py first!`);
    
    // Display helpful information for Termux users
    console.log('\n📋 Quick Start:');
    console.log('1. Connect your drone via USB OTG cable');
    console.log('2. Start mavlink_server.py in another terminal');
    console.log('3. Open Chrome and go to http://localhost:8080');
    console.log('4. Test connection and controls in a safe area');
    
    console.log('\n🔧 Troubleshooting:');
    console.log('- Check USB permissions: ls -la /dev/ttyUSB*');
    console.log('- Verify MAVLink output on drone is enabled');
    console.log('- Check flight controller parameters: SERIAL1_PROTOCOL=2');
    
    console.log('\n⚠️  SAFETY REMINDER:');
    console.log('- Always test in a safe, open area');
    console.log('- Keep traditional RC controller as backup');
    console.log('- Follow local drone regulations');
    console.log('- Never fly over people or property');
});

// Display network interfaces for easy access
const os = require('os');
const networks = os.networkInterfaces();

console.log('\n🌐 Available Network Interfaces:');
Object.keys(networks).forEach(interfaceName => {
    networks[interfaceName].forEach(network => {
        if (network.family === 'IPv4' && !network.internal) {
            console.log(`   ${interfaceName}: http://${network.address}:${PORT}`);
        }
    });
});

module.exports = app;