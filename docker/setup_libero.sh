#!/bin/bash
# Roll-JEPA LIBERO Setup Script
# Run this inside the Docker container after mounting the repo

set -e

echo "=== Roll-JEPA LIBERO Setup ==="

# Set environment variables
export LIBERO_HOME=/workspace/LIBERO-master
export LIBERO_CONFIG_PATH=/workspace/.libero_config
export MUJOCO_GL=egl
export PYOPENGL_PLATFORM=egl
export PYTHONPATH=/workspace/LIBERO-master:$PYTHONPATH

# Install dependencies
echo "Installing gym and h5py..."
uv pip install --python /lerobot/.venv/bin/python3 gym==0.26.2 h5py==3.16.0

# Initialize LIBERO config
echo "Initializing LIBERO config..."
mkdir -p $LIBERO_CONFIG_PATH
echo "n" | /lerobot/.venv/bin/python3 -c "import sys; sys.path.insert(0, '$LIBERO_HOME'); import libero.libero"

# Verify LIBERO assets
echo "Verifying LIBERO assets..."
/lerobot/.venv/bin/python3 -c "
import sys
sys.path.insert(0, '$LIBERO_HOME')
from libero.libero import get_libero_path
assets = get_libero_path('assets')
print(f'Assets path: {assets}')
import os
assert os.path.exists(assets), f'Assets not found at {assets}'
print('Assets OK')
"

# Test LIBERO environment creation
echo "Testing LIBERO environment..."
/lerobot/.venv/bin/python3 -c "
import sys
sys.path.insert(0, '$LIBERO_HOME')
from libero.libero import benchmark, get_libero_path
from libero.libero.envs import OffScreenRenderEnv

b = benchmark.get_benchmark_dict()['libero_spatial']()
task = b.get_task(0)
bddl = get_libero_path('bddl_files') + '/' + task.problem_folder + '/' + task.bddl_file
env = OffScreenRenderEnv(bddl_file_name=bddl, camera_heights=256, camera_widths=256)
obs = env.reset()
print('LIBERO environment test PASSED')
print(f'Task: {task.language}')
"

echo "=== Setup Complete ==="
echo "Environment variables set. You can now run training/evaluation."