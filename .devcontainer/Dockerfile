FROM nvidia/cuda:12.9.2-cudnn-runtime-ubuntu24.04

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG DEBIAN_FRONTEND=noninteractive
ARG USERNAME=vscode
ARG USER_UID=1000
ARG USER_GID=${USER_UID}
ARG COLCON_PARALLEL_WORKERS=2

ENV LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    ROS_DISTRO=jazzy \
    VIRTUAL_ENV=/opt/venv \
    PATH=/opt/venv/bin:${PATH} \
    PYTHONPATH=/workspace/ros2_ws/src/daaam/src \
    NVIDIA_VISIBLE_DEVICES=all \
    NVIDIA_DRIVER_CAPABILITIES=compute,utility,video

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        gnupg \
        locales \
        software-properties-common \
    && locale-gen en_US en_US.UTF-8 \
    && update-locale LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 \
    && add-apt-repository universe \
    && curl -sSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key \
        -o /usr/share/keyrings/ros-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/ros-archive-keyring.gpg] http://packages.ros.org/ros2/ubuntu $(. /etc/os-release && echo "${UBUNTU_CODENAME}") main" \
        > /etc/apt/sources.list.d/ros2.list \
    && apt-get update && apt-get install -y --no-install-recommends \
        bash-completion \
        build-essential \
        cmake \
        ffmpeg \
        git \
        glpk-utils \
        libgl1 \
        libglib2.0-0 \
        libglpk-dev \
        libgoogle-glog-dev \
        libeigen3-dev \
        libomp-dev \
        libsm6 \
        libxext6 \
        libxrender1 \
        nano \
        ninja-build \
        nlohmann-json3-dev \
        pkg-config \
        python3-argcomplete \
        python3-colcon-common-extensions \
        python3-dev \
        python3-pip \
        python3-rosdep \
        python3-tk \
        python3-vcstool \
        python3-venv \
        ros-dev-tools \
        ros-${ROS_DISTRO}-cv-bridge \
        ros-${ROS_DISTRO}-rclpy \
        ros-${ROS_DISTRO}-ros-base \
        ros-${ROS_DISTRO}-sensor-msgs \
        ros-${ROS_DISTRO}-tf2-ros \
        sudo \
        tmux \
        unzip \
        vim \
        wget \
    && rm -rf /var/lib/apt/lists/*

RUN if ! getent group "${USER_GID}" >/dev/null; then groupadd --gid "${USER_GID}" "${USERNAME}"; fi \
    && if id -u "${USERNAME}" >/dev/null 2>&1; then \
        usermod --gid "${USER_GID}" "${USERNAME}"; \
    elif getent passwd "${USER_UID}" >/dev/null; then \
        EXISTING_USER="$(getent passwd "${USER_UID}" | cut -d: -f1)"; \
        usermod --login "${USERNAME}" --home "/home/${USERNAME}" --move-home "${EXISTING_USER}"; \
        usermod --gid "${USER_GID}" "${USERNAME}"; \
    else \
        useradd --uid "${USER_UID}" --gid "${USER_GID}" -m "${USERNAME}"; \
    fi \
    && mkdir -p "/home/${USERNAME}" \
    && chown "${USER_UID}:${USER_GID}" "/home/${USERNAME}" \
    && echo "${USERNAME} ALL=(root) NOPASSWD:ALL" > "/etc/sudoers.d/${USERNAME}" \
    && chmod 0440 "/etc/sudoers.d/${USERNAME}"

RUN python3 -m venv --system-site-packages "${VIRTUAL_ENV}" \
    && python -m pip install --upgrade pip setuptools wheel

WORKDIR /tmp/daaam-build
COPY requirements.txt pyproject.toml README.md ./

# rclpy is provided by ROS 2 apt packages. The venv uses system site packages so
# ROS Python modules remain importable while project packages live in /opt/venv.
RUN grep -v -E '^[[:space:]]*rclpy[[:space:]]*$' requirements.txt > /tmp/requirements.docker.txt \
    && python -m pip install --no-cache-dir -r /tmp/requirements.docker.txt \
    && python -m pip install --no-cache-dir pyem catkin_pkg lark cvxopt \
    && rm -rf /tmp/daaam-build

RUN rosdep init || true \
    && rosdep update --rosdistro="${ROS_DISTRO}" || true

WORKDIR /workspace/ros2_ws/src/daaam
COPY . /workspace/ros2_ws/src/daaam

# Follow INSTALL.md's manual workspace setup. The package manifest uses SSH
# GitHub URLs, so convert them to HTTPS for non-interactive Docker builds.
# Install the plain-CMake small_gicp package into /usr/local so packages that do
# not declare it as a colcon dependency can still discover its CMake config.
RUN source "/opt/ros/${ROS_DISTRO}/setup.bash" \
    && cd /workspace/ros2_ws/src \
    && sed -E 's#git@github.com:#https://github.com/#' daaam/install/packages.yaml > /tmp/daaam-packages.https.yaml \
    && vcs import . < /tmp/daaam-packages.https.yaml --workers 1 --skip-existing \
    && rm /tmp/daaam-packages.https.yaml \
    && bash daaam/install/apply_hydra_patch.sh hydra \
    && apt-get update \
    && rosdep install --from-paths . --ignore-src -r -y --rosdistro="${ROS_DISTRO}" \
    && cmake -S small_gicp -B small_gicp/build -DCMAKE_BUILD_TYPE=Release \
    && cmake --build small_gicp/build --parallel "${COLCON_PARALLEL_WORKERS}" \
    && cmake --install small_gicp/build \
    && rm -rf /var/lib/apt/lists/* \
    && printf '%s\n' \
        '---' \
        'build:' \
        '  symlink-install: true' \
        '  packages-skip: [khronos_msgs, khronos_ros, khronos_eval, hydra_multi_ros, spark_fast_lio, ouroboros_ros, ouroboros_msgs, small_gicp]' \
        '  cmake-args:' \
        '    - --no-warn-unused-cli' \
        '    - -DCMAKE_BUILD_TYPE=RelWithDebInfo' \
        '    - -DCONFIG_UTILS_ENABLE_ROS=OFF' \
        '    - -DCMAKE_EXPORT_COMPILE_COMMANDS=ON' \
        '    - -DGTSAM_USE_SYSTEM_EIGEN=ON' \
        > /workspace/ros2_ws/colcon_defaults.yaml
RUN source "/opt/ros/${ROS_DISTRO}/setup.bash" \
    && cd /workspace/ros2_ws \
    && colcon build --symlink-install --parallel-workers "${COLCON_PARALLEL_WORKERS}" \
    && source /workspace/ros2_ws/install/setup.bash \
    && python -m pip install --no-cache-dir -e /workspace/ros2_ws/src/spark_dsg \
    && python -m pip install --no-cache-dir --no-deps -e /workspace/ros2_ws/src/daaam

RUN echo "source /opt/ros/${ROS_DISTRO}/setup.bash" >> /etc/bash.bashrc \
    && echo "if [ -f /workspace/ros2_ws/install/setup.bash ]; then source /workspace/ros2_ws/install/setup.bash; fi" >> /etc/bash.bashrc \
    && echo "source ${VIRTUAL_ENV}/bin/activate" >> /etc/bash.bashrc \
    && echo "export PYTHONPATH=/workspace/ros2_ws/src/daaam/src:\${PYTHONPATH:-}" >> /etc/bash.bashrc \
    && echo "export CODA_ROOT_DIR=\${CODA_ROOT_DIR:-/workspace/ros2_ws/src/daaam/data/coda}" >> /etc/bash.bashrc \
    && echo "export DAAAM_DATA_DIR=\${DAAAM_DATA_DIR:-/workspace/ros2_ws/src/daaam/data}" >> /etc/bash.bashrc

RUN chown -R "${USER_UID}:${USER_GID}" "${VIRTUAL_ENV}" /workspace/ros2_ws

# Hydra's colcon package installs its C++ libraries only. Build its separately
# packaged Python binding against the completed workspace as the development
# user, keeping both the editable source link and venv writable at runtime.
USER ${USERNAME}
RUN source "/opt/ros/${ROS_DISTRO}/setup.bash" \
    && source /workspace/ros2_ws/install/setup.bash \
    && python -m pip install --no-cache-dir -e /workspace/ros2_ws/src/hydra
USER root

# Docker creates missing nested volume mountpoints as root. Create the VS Code
# server and cache targets up front so the non-root development user can write
# alongside the mounted volumes during container initialization.
RUN install -d -o "${USER_UID}" -g "${USER_GID}" \
        "/home/${USERNAME}/.vscode-server" \
        "/home/${USERNAME}/.vscode-server/extensions" \
        "/home/${USERNAME}/.cache" \
        "/home/${USERNAME}/.cache/huggingface" \
        "/home/${USERNAME}/.cache/torch" \
        "/home/${USERNAME}/.cache/pip"

WORKDIR /workspace/ros2_ws/src/daaam
USER ${USERNAME}
