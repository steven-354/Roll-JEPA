# Roll-JEPA with LIBERO support
# Based on huggingface/lerobot-gpu which has torch, mujoco, robosuite pre-installed
FROM huggingface/lerobot-gpu:latest

# Install additional dependencies for LIBERO
RUN uv pip install --python /lerobot/.venv/bin/python3 \
    gym==0.26.2 \
    h5py==3.16.0 \
    && echo "Dependencies installed"

# Set working directory
WORKDIR /workspace

# Copy Roll-JEPA code
COPY . /workspace/

# Set environment variables
ENV LIBERO_HOME=/workspace/LIBERO-master
ENV LIBERO_CONFIG_PATH=/tmp/libero_config
ENV MUJOCO_GL=egl
ENV PYOPENGL_PLATFORM=egl
ENV PYTHONPATH=/workspace/LIBERO-master:$PYTHONPATH

# Initialize LIBERO config (non-interactive) - use /tmp which is always writable
RUN mkdir -p /tmp/libero_config && \
    echo "n" | /lerobot/.venv/bin/python3 -c "import sys; sys.path.insert(0, '/workspace/LIBERO-master'); import libero.libero" || true

# Default command
CMD ["/bin/bash"]