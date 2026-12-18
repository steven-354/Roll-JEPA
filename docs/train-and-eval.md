# 训练与评测教程

## 1. 数据准备

训练数据在宿主机项目目录下（已 gitignore，不进版本库）：

| 目录 | 内容 | 大小 |
|---|---|---|
| `libero_dataset_original/` | 四个 suite 的原始 HDF5 演示 | — |
| `libero_dataset_hdf5_224/` | 渲染为 224×224 的 HDF5 训练数据 | 38GB |
| `data/` | 归一化统计等中间产物 | 16GB |

数据来源与渲染方法见根目录 `README.md` 的 Data preparation 一节（ModelScope 下载 + `libero_render_support` 渲染）。归一化统计 `configs/libero_all_stats_proprio7.json` 由 `scripts/calculate_joint_stats_roll_jepa.py` 生成。

## 2. 训练

### 2.1 配置文件

三个配置对应三种主干（ResNet-18）解冻策略，均在 `configs/`：

| 配置 | 策略 | 用途 |
|---|---|---|
| `libero_unfreeze30_roll_jepa.yaml` | epoch 30 解冻主干，视觉 lr 1e-4 | **默认推荐**（README 实验 2，最佳 96.70%） |
| `libero_unfreeze20_lr5e-5_roll_jepa.yaml` | epoch 20 解冻，视觉 lr 5e-5 | 消融对照 |
| `libero_frozen_roll_jepa.yaml` | 全程冻结 | 消融对照 |

配置里关键项（以 unfreeze30 为例）：

```yaml
dataset:
  dataset_dirs:
    libero_goal: /workspace/libero_dataset_hdf5_224/libero_goal_hdf5_224
    libero_spatial: /workspace/libero_dataset_hdf5_224/libero_spatial_hdf5_224
    libero_object: /workspace/libero_dataset_hdf5_224/libero_object_hdf5_224
    libero_10: /workspace/libero_dataset_hdf5_224/libero_10_hdf5_224
  norm_stats_path: configs/libero_all_stats_proprio7.json
  camera_names: [robot0_eye_in_hand]   # 单手腕相机
training:
  batch_size: 192
  epochs: 45
  save_interval_epoch: 4
  unfreeze_epoch: 30
```

注意：`dataset_dirs` 里的路径是**容器内路径**（`/workspace/...`），宿主机运行会找不到 —— 必须在 Docker 容器内跑。

### 2.2 启动训练

命令模板见 [docker-deploy.md](docker-deploy.md) 4.1 节。要点：

- 训练日志：`checkpoints/train.log`（tee 输出）
- 产出目录：`checkpoints/roll_jepa_<时间戳>/`，含各 epoch checkpoint、`config_roll_jepa.yaml` 快照、`tensorboard/`

### 2.3 监控训练

```bash
docker logs -f roll-jepa-train          # 终端日志（epoch/step/loss/lr）
# TensorBoard: http://<host>:6006
```

TensorBoard 指标（`train_roll_jepa.py` 已接入）：

- `train/loss`、`train/action_loss`、`train/next_action_loss`、`train/future_feature_loss`
- `lr/vision`、`lr/action`、`lr/future`
- `epoch/mean_loss`、`epoch/batches`

### 2.4 收敛判断（本次实测参考）

| 阶段 | mean_loss |
|---|---|
| epoch 1 | 0.465 |
| epoch 30（解冻主干） | 0.091 → 0.141（短暂回弹，正常） |
| epoch 45 | 0.080（action ≈ 0.040，next_action ≈ 0.040，future_feature ≈ 0.0003） |

解冻后 loss 短暂回弹再降破前低是预期行为；若持续发散才需要干预。

## 3. 评测

### 3.1 入口

| 脚本 | 特点 |
|---|---|
| `eval_roll_jepa.py` | 单进程，类 `LiberoJEPA5BPTTEvaluator`，适合调试 |
| `eval_parallel_roll_jepa.py` | 多进程 spawn 并行，**正式评测用这个** |

### 3.2 并行评测参数

```bash
/lerobot/.venv/bin/python3 eval_parallel_roll_jepa.py \
  --config <run目录>/config_roll_jepa.yaml \
  --checkpoint <run目录>/checkpoint_epoch_45.pt \
  --task_suite libero_spatial \
  --num_trials 10 \        # 每任务试验次数（正式协议是 50，快速验证用 10）
  --num_workers 4 \        # 8GB 显存建议 ≤4；20 worker 会 OOM
  --chunk_timeout 1200 \
  --seed 8 \
  --no_video \             # 去掉可省磁盘；要视频就去掉此参数
  --output_dir log/rollout_roll_jepa/eval_epoch45/libero_spatial
```

四个 suite 的 max_steps 上限：spatial 240、object 300、goal 320、libero_10 540。

### 3.3 结果与产出

每个 suite 输出 `success_rates.json`：

```json
{
  "task_suite": "libero_spatial",
  "total_successes": 99, "expected_episodes": 100,
  "success_rate": 0.99,
  "tasks": { "<任务名>": { "successes": 10, "episodes": 10, "success_rate": 1.0 } }
}
```

本次结果（epoch 45，10 任务 × 10 trial）：

| Suite | 成功率 |
|---|---|
| libero_spatial | 99.0% |
| libero_object | 100.0% |
| libero_goal | 96.0% |
| libero_10 | 90.0% |
| 平均 | 96.25% |

与 π0.5 官方（96.85%，50 trial/任务）基本持平，详见对话记录。

### 3.4 视频回放

不带 `--no_video` 时会生成 `*success*.mp4` / `*failure*.mp4`，用 `test.ipynb` 回放（Jupyter 容器 8888 端口）。

## 4. 快速验证清单

跑通一次完整流程的最小步骤：

1. 数据就位（三个数据目录存在）
2. `docker build -t roll-jepa:latest -f docker/Dockerfile .`（或复用已有镜像）
3. 起训练容器 → `docker logs -f` 看到 `epoch=1 step=20 loss=...` 即正常
4. 等训练完成（45 epoch，RTX 5060 上数小时）
5. 起评测容器（模板见 docker-deploy.md 4.2）
6. 检查 4 个 `success_rates.json` 的 `complete: true` 和 `success_rate`