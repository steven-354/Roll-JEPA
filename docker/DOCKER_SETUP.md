# Roll-JEPA Docker Deployment Guide

## Prerequisites

- Docker with NVIDIA GPU support (`--gpus all`)
- `huggingface/lerobot-gpu:latest` image (23GB, includes torch, mujoco, robosuite)
- RTX 5060 8GB GPU (or better)

## Quick Start

### 1. Build the Docker Image

```bash
cd /home/robot/workspace/mycode/Roll-JEPA/docker
docker build -t roll-jepa:latest -f docker/Dockerfile .
```

### 2. Run the Container

```bash
docker run -it --gpus all \
  -v /home/robot/workspace/mycode/Roll-JEPA:/workspace \
  roll-jepa:latest
```

### 3. Set Up Environment (inside container)

```bash
source /workspace/docker/env_setup.sh
bash /workspace/docker/setup_libero.sh
```

## Manual Setup (without Dockerfile)

If you prefer to use the base image directly:

```bash
docker run -it --gpus all \
  -v /home/robot/workspace/mycode/Roll-JEPA:/workspace \
  huggingface/lerobot-gpu:latest

# Inside container:
source /workspace/docker/env_setup.sh
uv pip install --python /lerobot/.venv/bin/python3 gym==0.26.2 h5py==3.16.0
bash /workspace/docker/setup_libero.sh
```

## Environment Variables

| Variable | Value | Description |
|----------|-------|-------------|
| `LIBERO_HOME` | `/workspace/LIBERO-master` | Path to LIBERO repository |
| `LIBERO_CONFIG_PATH` | `/workspace/.libero_config` | LIBERO config directory |
| `MUJOCO_GL` | `egl` | MuJoCo rendering backend |
| `PYOPENGL_PLATFORM` | `egl` | OpenGL platform |
| `PYTHONPATH` | `/workspace/LIBERO-master` | Python path for LIBERO imports |

## Training Data

Download the six archives from [Roll-JEPA on ModelScope](https://modelscope.cn/models/yangfan97/roll_jepa_libero/files):

1. `libero_goal.zip` - Original HDF5 demonstrations
2. `libero_spatial.zip` - Original HDF5 demonstrations
3. `libero_object.zip` - Original HDF5 demonstrations
4. `libero_10.zip` - Original HDF5 demonstrations
5. `libero_render_support.zip` - Rendering scripts and tools

Extract them:

```bash
export BASE=/workspace
export LIBERO_RAW_DIR=$BASE/libero_dataset_original
export DATA224=$BASE/libero_dataset_hdf5_224

mkdir -p $LIBERO_RAW_DIR $DATA224
unzip -q libero_goal.zip -d $LIBERO_RAW_DIR
unzip -q libero_spatial.zip -d $LIBERO_RAW_DIR
unzip -q libero_object.zip -d $LIBERO_RAW_DIR
unzip -q libero_10.zip -d $LIBERO_RAW_DIR
unzip -q libero_render_support.zip -d $DATA224
```

Then follow the rendering instructions in `libero_render_support.zip` to generate 224×224 training data.

## Training

```bash
# Inside container with environment sourced
python train_roll_jepa.py --config configs/libero_roll_jepa.yaml
```

## Evaluation

```bash
python eval_roll_jepa.py \
  --task_suite libero_spatial \
  --checkpoint_path checkpoints/roll_jepa_libero.pth \
  --max_tasks 10
```

## Troubleshooting

### LIBERO Assets Not Found

If you see `FileNotFoundError: assets/scenes/...`, ensure `LIBERO-master/libero/libero/assets/` exists:

```bash
ls /workspace/LIBERO-master/libero/libero/assets/
```

### GPU Not Available

Check GPU inside container:

```bash
/lerobot/.venv/bin/python3 -c "import torch; print(torch.cuda.is_available())"
```

### Network Issues in Container

If downloads fail inside the container, the host proxy (`127.0.0.1:7897`) may not be reachable. Download files on the host first, then mount them into the container.

## File Structure

```
Roll-JEPA/
├── docker/              # Docker deployment files (this directory)
│   ├── Dockerfile       # Docker image definition
│   ├── env_setup.sh     # Environment variables
│   ├── setup_libero.sh  # LIBERO setup script
│   └── DOCKER_SETUP.md  # This guide
├── LIBERO-master/       # LIBERO repository with assets
│   └── libero/libero/
│       ├── assets/      # 405MB of 3D assets
│       ├── bddl_files/  # Task definitions
│       └── init_files/  # Initial states
├── models/              # JEPA model definitions
├── configs/             # Training configs
├── dataloader/          # Data loading
├── scripts/             # Utility scripts
├── utils/               # Utilities including libero_env_roll_jepa.py
├── train_roll_jepa.py   # Training entry point
├── eval_roll_jepa.py    # Evaluation entry point
└── eval_parallel_roll_jepa.py  # Parallel evaluation
```