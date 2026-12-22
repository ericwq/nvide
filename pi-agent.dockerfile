# pi-agent.dockerfile
FROM ubuntu:26.04

LABEL maintainer="ericwq057@qq.com"

# 开启 pipefail + errexit，管道失败直接终止构建
SHELL ["/bin/bash", "-o", "pipefail", "-e", "-c"]

# 设置时区上海
# DEBIAN_FRONTEND 不写进 ENV（否则会烘进镜像，容器内交互式 apt 会异常），只在 apt 层内 export
ENV TZ=Asia/Shanghai

# 安装 curl ca-certificates + tzdata，增加 --no-install-recommends 消除 DL3015
# hadolint ignore=DL3008
RUN export DEBIAN_FRONTEND=noninteractive \
  && apt-get update \
  && apt-get install -y --no-install-recommends \
  ca-certificates \
  tzdata \
  zip \
  unzip \
  wget \
  curl \
  jq \
  git \
  ripgrep \
  fd-find \
  neovim \
  poppler-utils \
  python3 \
  python3-pip \
  python3-lxml \
  python3-venv \
  python3-openpyxl \
  openjdk-21-jdk-headless \
  openjdk-17-jdk-headless \
  maven \
  sudo \
  build-essential \
  pkg-config \
  libssl-dev \
  && curl -fsSL https://deb.nodesource.com/setup_24.x | bash - \
  && apt-get install -y --no-install-recommends nodejs \
  && ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
  && ln -sf /usr/bin/fdfind /usr/local/bin/fd \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

# 安装 python-docx 与 owlready2（OWL 2.0 本体库，纯 Python，Ubuntu 仓库无 apt 包）；
# 本文件 PATH 首位是 /opt/pyvenv，python3/pip 都是 venv 的，装进 venv 才能被默认 python3 import
# （venv 内 pip 不受 PEP 668 限制，无需 --break-system-packages；nono 的 pi-mono profile 已允许读 /opt/pyvenv/）
RUN python3 -m venv /opt/pyvenv
ENV PATH="/opt/pyvenv/bin:$PATH"
# hadolint ignore=DL3013
RUN python3 -m pip install --no-cache-dir python-docx owlready2 \
  && python3 -c 'import owlready2; print("owlready2", owlready2.VERSION)'

# 设置 JAVA_HOME
ARG DEFAULT_JDK=17
RUN ln -sfn "/usr/lib/jvm/java-${DEFAULT_JDK}-openjdk-$(dpkg --print-architecture)" /usr/lib/jvm/java-${DEFAULT_JDK}-openjdk
ENV JAVA_HOME=/usr/lib/jvm/java-${DEFAULT_JDK}-openjdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"
RUN update-alternatives --set java  "/usr/lib/jvm/java-${DEFAULT_JDK}-openjdk-$(dpkg --print-architecture)/bin/java" \
  && update-alternatives --set javac "/usr/lib/jvm/java-${DEFAULT_JDK}-openjdk-$(dpkg --print-architecture)/bin/javac"

# install Gradle
# apt 的 gradle 停在 4.4.1（2017 年），所以取官方发行包；Maven 则用 26.04 自带的 3.9.12，不必下载
ARG GRADLE_VERSION=9.9.1
RUN curl -fsSL https://services.gradle.org/distributions/gradle-${GRADLE_VERSION}-bin.zip -o /tmp/gradle.zip \
  && unzip -q /tmp/gradle.zip -d /opt \
  && ln -s /opt/gradle-${GRADLE_VERSION} /opt/gradle \
  && rm /tmp/gradle.zip
ENV GRADLE_HOME=/opt/gradle
ENV PATH="${GRADLE_HOME}/bin:${PATH}"

# 安装 nono
RUN VERSION=$(curl -fsSL https://api.github.com/repos/nolabs-ai/nono/releases/latest | jq -r '.tag_name' | sed 's/^v//') \
  && test -n "$VERSION" \
  && ARCH=$(dpkg --print-architecture) \
  && curl -fsSL -o "nono-cli_${VERSION}_${ARCH}.deb" \
  "https://github.com/nolabs-ai/nono/releases/download/v${VERSION}/nono-cli_${VERSION}_${ARCH}.deb" \
  && dpkg -i "nono-cli_${VERSION}_${ARCH}.deb" \
  && rm "nono-cli_${VERSION}_${ARCH}.deb"

# 安装 hadolint（Dockerfile linter），官方静态二进制，无需额外依赖
# 注意：资产名是 x86_64/arm64，不能直接用 dpkg --print-architecture 拼接
ARG HADOLINT_VERSION=v2.15.1
RUN ARCH=$(dpkg --print-architecture) \
  && case "$ARCH" in \
  amd64) HADOLINT_ARCH=x86_64 ;; \
  arm64) HADOLINT_ARCH=arm64 ;; \
  *) echo "unsupported arch for hadolint: $ARCH" >&2; exit 1 ;; \
  esac \
  && curl -fsSL -o /usr/local/bin/hadolint \
  "https://github.com/hadolint/hadolint/releases/download/${HADOLINT_VERSION}/hadolint-linux-${HADOLINT_ARCH}" \
  && chmod +x /usr/local/bin/hadolint \
  && hadolint --version

# 创建组 develop，创建用户 ide（默认 shell 为 bash），加入 sudo 组并免密，创建工作目录
RUN groupadd -g 2000 develop \
  && useradd -m -u 2000 -s /bin/bash -g develop ide \
  && usermod -aG sudo ide \
  && echo 'ide ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ide \
  && chmod 0440 /etc/sudoers.d/ide \
  && mkdir -p /home/ide \
  && chown -R ide:develop /home/ide

# 安装中文字体，以及 chrome 所需的库
# hadolint ignore=DL3008
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
  fonts-noto-cjk \
  libasound2t64 libatk-bridge2.0-0t64 libatk1.0-0t64 libcairo2 libcups2t64 \
  libdbus-1-3 libexpat1 libgbm1 libglib2.0-0t64 libnspr4 libnss3 libpango-1.0-0 \
  libxcomposite1 libxdamage1 libxfixes3 libxkbcommon0 libxrandr2 \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

# 切换工作目录
USER 2000:2000
WORKDIR /home/ide
ENV HOME=/home/ide

# # install rust, ast-grep, rust-analyzer
# RUN curl --proto '=https' --tlsv1.2 https://sh.rustup.rs -sSf | sh -s -- -y && \
#   $HOME/.cargo/bin/cargo install ast-grep --locked && \
#   $HOME/.cargo/bin/rustup component add rust-analyzer
# # rustup 只把 cargo/rust-analyzer 的 PATH 写进 ~/.profile（仅登录 shell 生效），
# # 非交互 shell（bash -c、docker exec）必须显式加进 ENV 才能找到 rust-analyzer
# ENV PATH=${HOME}/.cargo/bin:$PATH

ARG NPM_PATH=/home/ide/.npm-global
RUN mkdir -p ${NPM_PATH} \
  && npm config set prefix "${NPM_PATH}" \
  && chown -R ide:develop ${NPM_PATH}
ENV PATH=${NPM_PATH}/bin:$PATH

# nvim 的 node provider 需要全局 npm 包 neovim（否则 :checkhealth 报 provider 不可用）
# hadolint ignore=DL3016
RUN npm install -g neovim

# 安装 Mermaid CLI
# 浏览器必须用 mermaid-cli 自己那份 puppeteer 的 CLI 下载：puppeteer 按自身钉死的 build id 查找
# chrome-headless-shell，写死版本号（如 23.11.1）会随 mermaid-cli 升级而错位（12.x 已要求 puppeteer ^25），
# 版本错位时 mmdc 报 Could not find Chrome；另外新版 npm 会拦截 puppeteer 的 postinstall，不会自动下载
# hadolint ignore=DL3016
RUN npm install -g @mermaid-js/mermaid-cli \
  && MMDC_ROOT="$(npm root -g)/@mermaid-js/mermaid-cli" \
  && PUPPETEER_PKG="$(node -p "require.resolve('puppeteer/package.json', {paths: ['$MMDC_ROOT']})")" \
  && PUPPETEER_BIN="$(dirname "$(dirname "$PUPPETEER_PKG")")/.bin/puppeteer" \
  && test -x "$PUPPETEER_BIN" \
  && "$PUPPETEER_BIN" browsers install chrome-headless-shell \
  && echo 'graph TD; A-->B;' > /tmp/test.mmd \
  && echo '{"args": ["--no-sandbox", "--disable-setuid-sandbox"]}' > /tmp/puppeteer.json \
  && mmdc -i /tmp/test.mmd -o /tmp/test.svg --puppeteerConfigFile /tmp/puppeteer.json \
  && rm /tmp/test.mmd /tmp/test.svg /tmp/puppeteer.json \
  && npm cache clean --force

# 安装 pi agent
# hadolint ignore=DL3016
ENV PATH=${HOME}/.pi/agent/bin:$PATH
RUN curl -fsSL https://pi.dev/install.sh | sh \
  && pi install npm:pi-models-discovery

# 安装 lattice
ARG PI_SKILLS=${HOME}/.pi/agent/skills/
RUN mkdir -p ${PI_SKILLS} ${HOME}/.m2 ${HOME}/.gradle
# hadolint ignore=DL3003
RUN git clone https://github.com/techygarg/lattice.git && \
  cd lattice && \
  ./tools/install.sh ${PI_SKILLS} && \
  cd .. && rm -rf lattice

# 安装 nono, pi agent 配置文件
WORKDIR /home/ide
ARG NONO_PROFILE=/home/ide/.config/nono/profiles/
RUN mkdir -p ${NONO_PROFILE} && chown -R ide:develop ${NONO_PROFILE}
COPY --chown=ide:develop ./pi/pi-mono.json  ${NONO_PROFILE}/pi-mono.json
COPY --chown=ide:develop ./pi/AGENTS.md     ${HOME}/.pi/agent/AGENTS.md
COPY --chown=ide:develop ./pi/models.json   ${HOME}/.pi/agent/models.json
COPY --chown=ide:develop ./pi/.mermaid-puppeteer-config.json \
  ${HOME}/.cache/puppeteer/.mermaid-puppeteer-config.json
# setup LANG
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8

# 添加别名到 bashrc
RUN cat >> /home/ide/.bashrc <<'EOF'
alias np='nono run --profile pi-mono -- pi'
umask 022
EOF

# 默认进入交互式SHELL
CMD ["/bin/bash"]
