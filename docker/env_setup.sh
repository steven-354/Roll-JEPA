# Roll-JEPA LIBERO Environment Setup
# Source this file to set up environment variables

export LIBERO_HOME=/workspace/LIBERO-master
export LIBERO_CONFIG_PATH=/workspace/.libero_config
export MUJOCO_GL=egl
export PYOPENGL_PLATFORM=egl
export PYTHONPATH=/workspace/LIBERO-master:$PYTHONPATH
export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1

# Dataset paths (update these after downloading training data)
export LIBERO_RAW_DIR=/workspace/libero_dataset_original
export DATA224=/workspace/libero_dataset_hdf5_224

echo "Roll-JEPA LIBERO environment configured"
echo "LIBERO_HOME=$LIBERO_HOME"
echo "LIBERO_CONFIG_PATH=$LIBERO_CONFIG_PATH"