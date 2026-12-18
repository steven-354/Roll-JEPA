# Roll-JEPA 实操文档索引

本目录是 Roll-JEPA 在本机（Docker 部署）上的实操教程，与英文 README（方法/结果）互补。

| 文档 | 内容 |
|---|---|
| [docker-deploy.md](docker-deploy.md) | Docker 环境搭建：镜像构建、训练/评测/TensorBoard/Jupyter 容器启动命令 |
| [train-and-eval.md](train-and-eval.md) | 训练与评测完整流程：命令、参数说明、产出位置、监控方法 |
| [troubleshooting.md](troubleshooting.md) | 已踩过的坑与解决方案：torch.load 补丁、shm OOM、GPU 查询、代理等 |

## 当前机器状态速查

- 宿主机：`robot@hkzk`，项目目录 `/home/robot/workspace/mycode/Roll-JEPA`
- 镜像：`roll-jepa:latest`（基于 `huggingface/lerobot-gpu`，内置 torch/mujoco/robosuite）
- GPU：RTX 5060 8GB。**宿主机 `nvidia-smi` 不可用**，需在容器内查询：
  ```bash
  docker exec roll-jepa-tb nvidia-smi
  ```
- 运行中的服务容器：
  - `roll-jepa-tb` — TensorBoard，`http://<host>:6006`
  - `roll-jepa-nb` — Jupyter，`http://<host>:8888`
- 训练产出：`checkpoints/roll_jepa_20261217_120549/`（epoch 4–45 共 13 个 checkpoint + tensorboard）
- 评测产出：`log/rollout_roll_jepa/eval_epoch45/`（4 suite × 10 任务 × 10 trial，平均 96.25%）

## 目录结构

```
Roll-JEPA/
├── docker/                    # Docker 部署文件（Dockerfile、env_setup.sh、setup_libero.sh、DOCKER_SETUP.md）
├── configs/                   # 训练配置（frozen / unfreeze20 / unfreeze30）
├── dataloader/ models/ utils/ # 数据加载、模型、工具
├── scripts/                   # 统计计算、消融实验脚本
├── LIBERO-master/             # LIBERO 仿真环境（已 gitignore；benchmark/__init__.py 有 weights_only 补丁）
├── libero_dataset_original/   # 原始演示数据（已 gitignore）
├── libero_dataset_hdf5_224/   # 224×224 HDF5 训练数据（已 gitignore）
├── data/                      # 归一化统计等中间产物（已 gitignore）
├── checkpoints/               # 训练产出（已 gitignore）
├── log/                       # 评测产出（已 gitignore）
├── train_roll_jepa.py         # 训练入口（含 TensorBoard 记录）
├── eval_roll_jepa.py          # 单进程评测
├── eval_parallel_roll_jepa.py # 并行评测（多进程 spawn）
└── test.ipynb                 # 评测视频回放 notebook
```