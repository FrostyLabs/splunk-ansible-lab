#!/bin/bash
# Setup Python virtual environment for Ansible Windows management

set -e  # Exit on error

echo "==================================================="
echo "Setting up Python Virtual Environment for Ansible"
echo "==================================================="

# Check if venv already exists
if [ -d "venv" ]; then
    echo "Virtual environment already exists in ./venv"
    echo "To recreate, delete the venv directory first: rm -rf venv"
    exit 1
fi

# Create virtual environment
echo "Creating virtual environment..."
python3 -m venv venv

# Activate virtual environment
echo "Activating virtual environment..."
source venv/bin/activate

# Upgrade pip
echo "Upgrading pip..."
pip install --upgrade pip

# Install requirements
echo "Installing dependencies from requirements.txt..."
pip install -r requirements.txt

echo ""
echo "==================================================="
echo "Setup complete!"
echo "==================================================="
echo ""
echo "To activate the virtual environment, run:"
echo "  source venv/bin/activate"
echo ""
echo "To deactivate when done, run:"
echo "  deactivate"
echo ""
echo "Your Ansible environment is ready!"
echo "==================================================="
