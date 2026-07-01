#!/usr/bin/env bash
set -euo pipefail

export VIRTUAL_ENV="${VIRTUAL_ENV:-/opt/venv}"
export PATH="${VIRTUAL_ENV}/bin:${PATH}"
export PYTHONPATH="/workspace/ros2_ws/src/daaam/src:${PYTHONPATH:-}"

# ROS-generated setup scripts reference optional variables without defaults and
# therefore cannot be sourced while Bash nounset mode is enabled.
set +u
if [ -n "${ROS_DISTRO:-}" ] && [ -f "/opt/ros/${ROS_DISTRO}/setup.bash" ]; then
	source "/opt/ros/${ROS_DISTRO}/setup.bash"
fi

if [ -f /workspace/ros2_ws/install/setup.bash ]; then
	source /workspace/ros2_ws/install/setup.bash
fi
set -u

cd /workspace/ros2_ws/src/daaam

python -m pip install --no-deps -e .
mkdir -p data checkpoints output

echo
echo "=== DAAAM development container checks ==="
echo "Workspace: $(pwd)"
echo "Python: $(python --version)"
echo "Pip: $(python -m pip --version)"
echo "ROS_DISTRO: ${ROS_DISTRO:-not set}"
echo "DAAAM_DATA_DIR: ${DAAAM_DATA_DIR:-not set}"
echo "CODA_ROOT_DIR: ${CODA_ROOT_DIR:-not set}"
if [ -f /workspace/ros2_ws/install/setup.bash ]; then
	echo "ROS workspace: /workspace/ros2_ws/install/setup.bash"
else
	echo "ROS workspace: not built"
fi
echo

echo "=== NVIDIA driver/runtime ==="
if command -v nvidia-smi >/dev/null 2>&1; then
	nvidia-smi
else
	echo "nvidia-smi not found. Check that the host has the NVIDIA Container Toolkit installed."
fi
echo

echo "=== PyTorch CUDA check ==="
python - <<'PY'
import sys

import torch

print(f"Python: {sys.version.split()[0]}")
print(f"PyTorch: {torch.__version__}")
print(f"PyTorch CUDA runtime: {torch.version.cuda}")
print(f"CUDA available: {torch.cuda.is_available()}")
if torch.cuda.is_available():
    capability = torch.cuda.get_device_capability(0)
    arch_list = torch.cuda.get_arch_list()
    print(f"GPU: {torch.cuda.get_device_name(0)}")
    print(f"GPU capability: sm_{capability[0]}{capability[1]}")
    print(f"PyTorch arch list: {arch_list}")
    print(f"Blackwell sm_120 supported: {'sm_120' in arch_list}")
PY

echo
echo "=== Import checks ==="
python - <<'PY'
import importlib

modules = ["daaam", "cv2", "rclpy", "spark_dsg", "hydra_python", "torch"]
for module_name in modules:
    module = importlib.import_module(module_name)
    version = getattr(module, "__version__", "ok")
    print(f"{module_name}: {version}")
PY

cat <<'EOF'

Useful verification commands:
  nvidia-smi
  python -c "import torch; print(torch.__version__, torch.cuda.is_available(), torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'no gpu')"
  python -c "import daaam, cv2, rclpy, spark_dsg, hydra_python; print('imports ok')"
  source /workspace/ros2_ws/install/setup.bash
  colcon list --base-paths /workspace/ros2_ws/src
  echo "$CODA_ROOT_DIR"
  ls -la "$DAAAM_DATA_DIR"

To rebuild the compiled workspace after changing C++/ROS dependencies:
  cd /workspace/ros2_ws
  colcon build --continue-on-error --parallel-workers 2
EOF
