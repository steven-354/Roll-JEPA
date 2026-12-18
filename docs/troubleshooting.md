# 踩坑记录与解决方案

以下全部是本项目实际遇到并解决的问题，按出现频率排序。

## 1. torch.load 拒绝加载 LIBERO 初始状态（评测必踩）

**现象**：评测 worker 在 `get_task_init_states` 处崩溃：

```
_pickle.UnpicklingError: Weights only load failed. ... GLOBAL numpy.core.multiarray._reconstruct
```

**原因**：PyTorch 2.6+ 的 `torch.load` 默认 `weights_only=True`，而 LIBERO 的 `benchmark/__init__.py:164` 用 `torch.load(init_states_path)` 加载 numpy pickle 文件。训练路径不走这里，所以训练不受影响，**只有评测会崩**。

**解决**（已应用到本地 `LIBERO-master`）：

```python
# LIBERO-master/libero/libero/benchmark/__init__.py:164
init_states = torch.load(init_states_path, weights_only=False)  # 本地可信文件
```

替代方案：设环境变量 `TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1`（torch 2.6 的逃生门）。

注意：`LIBERO-master/` 已被 gitignore，换机器要重新打此补丁。

## 2. 并行评测 shm OOM

**现象**：评测 worker 莫名退出 / `Bus error`。

**原因**：Docker 默认 `/dev/shm` 只有 64MB，多进程评测共享内存不够。

**解决**：容器加 `--shm-size=16g`。另外 8GB 显存上 `--num_workers` 不要超过 4（脚本默认 20 会 OOM，`scripts/train_eval_roll_jepa.sh` 里有 15/10 的降级逻辑可参考）。

## 3. 宿主机 nvidia-smi 不可用

**现象**：宿主机执行 `nvidia-smi` 报错（驱动/权限问题）。

**解决**：进容器查：

```bash
docker exec roll-jepa-tb nvidia-smi
```

容器内 GPU 直通正常，不影响训练/评测。

## 4. 容器内写不了 /workspace

**现象**：`PermissionError` 或文件属主变成 nobody。

**原因**：宿主机目录属主是 robot，容器默认用户不同。

**解决**：容器加 `-u root`。评测/训练产出的文件在宿主机上属主显示为 nobody:nogroup 属正常现象，不影响读取。

## 5. tee 写日志报 No such file

**现象**：`tee: checkpoints/train.log: No such file or directory`

**解决**：先 `mkdir -p checkpoints`（或确保 run 目录已创建再 tee）。

## 6. 配置路径指向不存在的目录

**现象**：`FileNotFoundError: /root/autodl-tmp/...`

**原因**：configs 里的 `dataset_dirs` 是历史机器的绝对路径。

**解决**：统一改为 `/workspace/...`（容器内路径）。`scripts/run_unfreeze_ablations_roll_jepa.py` 里仍残留旧路径，用到时需自行 sed。

## 7. 管道吞掉退出码

**现象**：`docker logs` 里显示 `rc=0` 但实际评测失败。

**原因**：`cmd 2>&1 | tail -60` 的退出码是 `tail` 的，不是 python 的。

**解决**：以日志内容判断（看 `success_rates.json` 的 `complete` 字段、worker 报错），或去掉管道直接看完整输出。

## 8. 重复训练容器

**现象**：同一份训练被起了两个容器，抢 GPU。

**解决**：`docker ps` 检查，`docker stop <旧容器> && docker rm <旧容器>`。启动前确认没有同名/同任务容器在跑。

## 9. 容器内下载失败（代理问题）

**现象**：`pip`/模型下载超时。

**原因**：宿主机代理 `127.0.0.1:7897` 在容器内不可达。

**解决**：宿主机先下载，再挂载进容器；或容器内设置代理为宿主机 IP。

## 10. LIBERO 配置未初始化

**现象**：`import libero.libero` 报缺配置文件。

**解决**：容器内执行：

```bash
mkdir -p /tmp/libero_config
echo n | /lerobot/.venv/bin/python3 -c "import sys; sys.path.insert(0, '/workspace/LIBERO-master'); import libero.libero"
```

`docker/Dockerfile` 构建时已做过一次，但 `LIBERO_CONFIG_PATH=/tmp/...` 是容器内路径，**新容器需要重做**（模板命令里已包含）。