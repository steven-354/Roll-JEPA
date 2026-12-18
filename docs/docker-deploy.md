# Docker 部署教程

本项目所有训练/评测都在 Docker 容器内运行，宿主机不需要装 torch/mujoco。

## 1. 前置条件

- Docker + NVIDIA Container Toolkit（`--gpus all` 可用）
- 基础镜像 `huggingface/lerobot-gpu:latest`（约 23GB，已含 torch、mujoco、robosuite）
- GPU 显存 ≥ 8GB（本项目实测 RTX 5060 8GB 可跑）

## 2. 构建镜像

镜像构建文件在 `docker/Dockerfile`，构建时以**项目根目录**为 context（Dockerfile 里 `COPY . /workspace/` 复制整个项目）：

```bash
cd /home/robot/workspace/mycode/Roll-JEPA
docker build -t roll-jepa:latest -f docker/Dockerfile .
```

Dockerfile 做了三件事：

1. 基于 `huggingface/lerobot-gpu:latest`，追加安装 `gym==0.26.2`、`h5py==3.16.0`
2. 设置环境变量：`LIBERO_HOME=/workspace/LIBERO-master`、`MUJOCO_GL=egl`、`PYTHONPATH` 等
3. 镜像内非交互式初始化 LIBERO 配置到 `/tmp/libero_config`

## 3. 启动容器（通用模板）

所有容器都把**项目目录挂载为 `/workspace`**，这样宿主机和容器路径一一对应：

```bash
docker run -d --name <容器名> --gpus all -u root --shm-size=16g \
  -v /home/robot/workspace/mycode/Roll-JEPA:/workspace \
  -w /workspace \
  -e LIBERO_HOME=/workspace/LIBERO-master \
  -e LIBERO_CONFIG_PATH=/tmp/libero_config \
  -e MUJOCO_GL=egl -e PYOPENGL_PLATFORM=egl \
  -e PYTHONPATH=/workspace/LIBERO-master \
  roll-jepa:latest <命令>
```

要点：

- `--shm-size=16g`：默认 64MB 会在并行评测时 OOM（见 troubleshooting.md）
- `-u root`：容器内 `/workspace` 挂载目录属主是 nobody，root 才能写
- 评测容器用完即删：`docker rm <容器名>`，避免堆积

## 4. 四种常用容器

### 4.1 训练容器

```bash
docker run -d --name roll-jepa-train --gpus all -u root --shm-size=16g \
  -v /home/robot/workspace/mycode/Roll-JEPA:/workspace -w /workspace \
  -e LIBERO_HOME=/workspace/LIBERO-master -e LIBERO_CONFIG_PATH=/tmp/libero_config \
  -e MUJOCO_GL=egl -e PYOPENGL_PLATFORM=egl -e PYTHONPATH=/workspace/LIBERO-master \
  roll-jepa:latest bash -c '
    mkdir -p /tmp/libero_config
    echo n | /lerobot/.venv/bin/python3 -c "import sys; sys.path.insert(0, \"/workspace/LIBERO-master\"); import libero.libero" >/dev/null 2>&1
    /lerobot/.venv/bin/python3 train_roll_jepa.py \
      --config configs/libero_unfreeze30_roll_jepa.yaml \
      2>&1 | tee checkpoints/train.log
  '
```

监控：`docker logs -f roll-jepa-train`；TensorBoard 见 4.3。

### 4.2 评测容器

逐 suite 串行、suite 内多进程并行（4 worker 适配 8GB 显存）：

```bash
docker run -d --name roll-jepa-eval --gpus all -u root --shm-size=16g \
  -v /home/robot/workspace/mycode/Roll-JEPA:/workspace -w /workspace \
  -e LIBERO_HOME=/workspace/LIBERO-master -e LIBERO_CONFIG_PATH=/tmp/libero_config \
  -e MUJOCO_GL=egl -e PYOPENGL_PLATFORM=egl -e PYTHONPATH=/workspace/LIBERO-master \
  roll-jepa:latest bash -c '
    mkdir -p /tmp/libero_config
    echo n | /lerobot/.venv/bin/python3 -c "import sys; sys.path.insert(0, \"/workspace/LIBERO-master\"); import libero.libero" >/dev/null 2>&1
    CKPT=/workspace/checkpoints/roll_jepa_20261217_120549/checkpoint_epoch_45.pt
    CFG=/workspace/checkpoints/roll_jepa_20261217_120549/config_roll_jepa.yaml
    for SUITE in libero_spatial libero_object libero_goal libero_10; do
      echo "=== START $SUITE $(date +%T) ==="
      /lerobot/.venv/bin/python3 eval_parallel_roll_jepa.py \
        --config "$CFG" --checkpoint "$CKPT" --task_suite "$SUITE" \
        --num_trials 10 --num_workers 4 --chunk_timeout 1200 \
        --seed 8 --no_video \
        --output_dir "/workspace/log/rollout_roll_jepa/eval_epoch45/$SUITE" \
        2>&1 | tail -60
      echo "=== DONE $SUITE $(date +%T) rc=$? ==="
    done
    echo "ALL DONE"
  '
```

注意：`| tail -60` 会吞掉退出码（`rc=0` 不代表成功），**以日志内容为准**。

### 4.3 TensorBoard 容器（常驻）

```bash
docker run -d --name roll-jepa-tb -p 6006:6006 \
  -v /home/robot/workspace/mycode/Roll-JEPA:/workspace -w /workspace \
  roll-jepa:latest \
  /lerobot/.venv/bin/tensorboard --logdir checkpoints --host 0.0.0.0
```

浏览器访问 `http://<宿主机IP>:6006`。

### 4.4 Jupyter 容器（常驻，可选）

```bash
docker run -d --name roll-jepa-nb -p 8888:8888 \
  -v /home/robot/workspace/mycode/Roll-JEPA:/workspace -w /workspace \
  roll-jepa:latest \
  /lerobot/.venv/bin/jupyter notebook --ip=0.0.0.0 --no-browser --allow-root
```

用于查看 `test.ipynb`（评测视频回放）等。

## 5. 容器内常用检查

```bash
# GPU 状态（宿主机 nvidia-smi 坏，必须进容器查）
docker exec roll-jepa-tb nvidia-smi

# Python 版本与 torch
docker exec roll-jepa-tb /lerobot/.venv/bin/python3 -c "import torch; print(torch.__version__, torch.cuda.is_available())"

# 停止 / 删除容器
docker stop <容器名> && docker rm <容器名>
```

## 6. 环境变量速查

| 变量 | 值 | 说明 |
|---|---|---|
| `LIBERO_HOME` | `/workspace/LIBERO-master` | LIBERO 源码位置 |
| `LIBERO_CONFIG_PATH` | `/tmp/libero_config` | LIBERO 配置目录（镜像内已初始化；容器内重建也可） |
| `MUJOCO_GL` / `PYOPENGL_PLATFORM` | `egl` | 无头渲染后端 |
| `PYTHONPATH` | `/workspace/LIBERO-master` | 让 `import libero` 生效 |

容器内 Python 一律用 `/lerobot/.venv/bin/python3`（Python 3.12，含全部依赖），不要用系统 python。