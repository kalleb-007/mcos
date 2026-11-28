#!/usr/bin/env bash
# MCos - criar-mcos.sh
# Monta o ISO do MCos com live-build. Rodar como root em Debian/Ubuntu:
#   sudo apt install live-build debootstrap debian-archive-keyring
#   sudo ./criar-mcos.sh
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")" && pwd)"

# Usuário e senha do sistema (troque aqui se quiser outros)
USUARIO="caleb"
NOME_COMPLETO="Caleb"
SENHA="2132"

# Ferramentas necessárias para montar a ISO (BIOS + UEFI)
if command -v apt-get >/dev/null 2>&1; then
  apt-get update
  apt-get install -y live-build debootstrap debian-archive-keyring \
    xorriso syslinux syslinux-common isolinux squashfs-tools mtools dosfstools \
    grub-pc-bin grub-efi-amd64-bin
fi
rm -rf "$RAIZ/build"
mkdir -p "$RAIZ/build"
cd "$RAIZ/build"

lb config \
  --distribution trixie \
  --architectures amd64 \
  --archive-areas "main contrib non-free non-free-firmware" \
  --debian-installer none \
  --binary-image iso-hybrid \
  --apt-recommends false \
  --iso-volume "MCOS" \
  --iso-application "MCos" \
  --image-name "mcos" \
  --bootloaders "syslinux,grub-efi" \
  --memtest none \
  --bootappend-live "boot=live components quiet locales=pt_BR.UTF-8 keyboard-layouts=br timezone=America/Fortaleza"

C=config
mkdir -p $C/package-lists $C/hooks/live
mkdir -p $C/includes.chroot/usr/local/bin
mkdir -p $C/includes.chroot/usr/share/applications
mkdir -p $C/includes.chroot/etc/skel/.config/autostart
mkdir -p $C/includes.chroot/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml

# ---------------------------------------------------------------- pacotes
cat > $C/package-lists/mcos.list.chroot <<'EOF'
xfce4
xfce4-taskmanager
xfce4-notifyd
xfce4-terminal
thunar
lightdm
plank
network-manager
network-manager-gnome
wpasupplicant
iw
firmware-linux
firmware-iwlwifi
firmware-realtek
firmware-atheros
firmware-misc-nonfree
zram-tools
pipewire-audio
epiphany-browser
weston
fonts-noto
sudo
ca-certificates
xserver-xorg
xserver-xorg-input-libinput
xserver-xorg-video-all
libgl1-mesa-dri
mesa-vulkan-drivers
lightdm-gtk-greeter
adwaita-icon-theme
gvfs
udisks2
thunar-volman
polkitd
pkexec
locales
keyboard-configuration
console-setup
git
file
zenity
xdg-user-dirs
libglib2.0-bin
sassc
libglib2.0-dev-bin
libxml2-utils
orca
onboard
wine
winetricks
dosbox
calamares
calamares-settings-debian
EOF

# ---------------------------------------------------------------- hooks
# ---------------------------------------------------------------- usuário
mkdir -p $C/includes.chroot/etc/live/config.conf.d
cat > $C/includes.chroot/etc/live/config.conf.d/mcos.conf <<EOF
LIVE_USERNAME="$USUARIO"
LIVE_USER_FULLNAME="$NOME_COMPLETO"
EOF

cat > $C/hooks/live/0005-usuario.hook.chroot <<EOF
#!/bin/bash
set -e
useradd -m -s /bin/bash -c "$NOME_COMPLETO" $USUARIO
echo "$USUARIO:$SENHA" | chpasswd
for g in sudo audio video plugdev netdev cdrom bluetooth scanner; do
  getent group \$g >/dev/null && usermod -aG \$g $USUARIO || true
done
cp -rn /etc/skel/. /home/$USUARIO/ || true
chown -R $USUARIO:$USUARIO /home/$USUARIO
echo "OK: usuario $USUARIO criado"
EOF

cat > $C/hooks/live/0010-i386-wine.hook.chroot <<'EOF'
#!/bin/bash
set -e
dpkg --add-architecture i386
apt-get update
apt-get install -y wine32:i386 libwine:i386
EOF

cat > $C/hooks/live/0020-whitesur.hook.chroot <<'EOF'
#!/bin/bash
# Se o tema falhar, o ISO continua sendo gerado (com aviso no log)
cd /tmp
if git clone --depth=1 https://github.com/vinceliuice/WhiteSur-gtk-theme.git \
   && (cd WhiteSur-gtk-theme && ./install.sh -d /usr/share/themes); then
  echo "OK: tema WhiteSur instalado"
else
  echo "AVISO: tema WhiteSur NAO foi instalado"
fi
if git clone --depth=1 https://github.com/vinceliuice/WhiteSur-icon-theme.git \
   && (cd WhiteSur-icon-theme && ./install.sh -d /usr/share/icons); then
  echo "OK: icones WhiteSur instalados"
else
  echo "AVISO: icones WhiteSur NAO foram instalados"
fi
rm -rf /tmp/WhiteSur-*
exit 0
EOF
cat > $C/hooks/live/0030-waydroid.hook.chroot <<'EOF'
#!/bin/bash
# Se falhar, o ISO continua sendo gerado (com aviso no log)
echo "deb http://deb.debian.org/debian trixie-backports main" > /etc/apt/sources.list.d/backports.list
apt-get update
if apt-get install -y -t trixie-backports waydroid; then
  echo "OK: waydroid instalado"
else
  echo "AVISO: waydroid NAO foi instalado"
fi
if apt-get install -y lxpolkit; then
  echo "OK: agente de senha instalado"
else
  echo "AVISO: agente de senha NAO foi instalado"
fi
exit 0
EOF
chmod +x $C/hooks/live/*.hook.chroot

# ------------------------------------------------- configuração do usuário
# Gerenciador de tarefas no Ctrl+Shift+Esc
cat > $C/includes.chroot/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-keyboard-shortcuts.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-keyboard-shortcuts" version="1.0">
  <property name="commands" type="empty">
    <property name="custom" type="empty">
      <property name="&lt;Primary&gt;&lt;Shift&gt;Escape" type="string" value="xfce4-taskmanager"/>
      <property name="override" type="bool" value="true"/>
    </property>
  </property>
</channel>
EOF

# Tema WhiteSur
cat > $C/includes.chroot/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="WhiteSur-Light"/>
    <property name="IconThemeName" type="string" value="WhiteSur"/>
  </property>
</channel>
EOF

# Dock Plank na inicialização
cat > $C/includes.chroot/etc/skel/.config/autostart/plank.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Dock
Exec=plank
EOF

# ------------------------------------------------- gerenciador de jogos
cat > $C/includes.chroot/usr/local/bin/mcos-jogos <<'EOF'
#!/usr/bin/env bash
# Escolhe a pasta de um jogo, detecta o tipo (Windows ou DOS),
# configura o ambiente e cria o atalho na área de trabalho.
set -euo pipefail

pasta=$(zenity --file-selection --directory --title="Escolha a pasta do jogo") || exit 0
nome=$(basename "$pasta")
slug=$(echo "$nome" | tr '[:upper:] ' '[:lower:]-' | tr -cd 'a-z0-9-')

mapfile -t todos < <(find "$pasta" -maxdepth 3 -iname '*.exe' | sort)
candidatos=()
for e in "${todos[@]}"; do
  b=$(basename "$e" | tr '[:upper:]' '[:lower:]')
  case "$b" in *setup*|*install*|*unins*|*redist*|*vcredist*|*dxsetup*) continue;; esac
  candidatos+=("$e")
done

if [ ${#candidatos[@]} -eq 0 ]; then
  zenity --error --text="Nenhum executável encontrado em:\n$pasta"
  exit 1
elif [ ${#candidatos[@]} -eq 1 ]; then
  exe="${candidatos[0]}"
else
  exe=$(zenity --list --title="Qual é o executável do jogo?" --column="Arquivo" "${candidatos[@]}") || exit 0
fi

if file -b "$exe" | grep -qi 'PE32\|PE32+'; then tipo=wine; else tipo=dos; fi

base="$HOME/.local/share/mcos"
mkdir -p "$base/jogos" "$base/prefixos"

if [ "$tipo" = wine ]; then
  prefixo="$base/prefixos/$slug"
  (
    export WINEARCH=win32 WINEPREFIX="$prefixo" WINEDEBUG=-all
    wineboot -u
  ) | zenity --progress --pulsate --auto-close --no-cancel --text="Configurando compatibilidade (32 bits)..."
else
  prefixo=""
fi

cat > "$base/jogos/$slug.conf" <<CONF
NOME="$nome"
TIPO="$tipo"
PASTA="$pasta"
EXE="$exe"
PREFIXO="$prefixo"
CONF

desk=$(xdg-user-dir DESKTOP)
mkdir -p "$desk"
atalho="$desk/$nome.desktop"
cat > "$atalho" <<DESK
[Desktop Entry]
Type=Application
Name=$nome
Exec=mcos-lancar $slug
Icon=applications-games
Terminal=false
Categories=Game;
DESK
chmod +x "$atalho"
gio set "$atalho" metadata::trusted true 2>/dev/null || true

zenity --info --text="Pronto! O atalho \"$nome\" foi criado na área de trabalho."
EOF

cat > $C/includes.chroot/usr/local/bin/mcos-lancar <<'EOF'
#!/usr/bin/env bash
# Abre um jogo registrado pelo mcos-jogos. Uso: mcos-lancar <slug>
set -euo pipefail
source "$HOME/.local/share/mcos/jogos/$1.conf"
cd "$(dirname "$EXE")"

if [ "$TIPO" = wine ]; then
  export WINEARCH=win32 WINEPREFIX="$PREFIXO" WINEDEBUG=-all
  exec wine "$EXE"
else
  rel="${EXE#"$PASTA"/}"
  reldir="$(dirname "$rel")"
  arq="$(basename "$rel")"
  cmds=(-c "mount c \"$PASTA\"" -c "c:")
  [ "$reldir" != "." ] && cmds+=(-c "cd ${reldir//\//\\}")
  exec dosbox -fullscreen "${cmds[@]}" -c "$arq" -c "exit"
fi
EOF

cat > $C/includes.chroot/usr/share/applications/mcos-jogos.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Adicionar Jogo
Comment=Configura um jogo e cria o atalho na área de trabalho
Exec=mcos-jogos
Icon=applications-games
Terminal=false
Categories=Game;
EOF


# ------------------------------------------------- Android (Waydroid)
# Configuração inicial (uma vez): baixa o Android e liga o modo várias janelas
cat > $C/includes.chroot/usr/local/bin/mcos-android-config <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
zenity --question --text="Vai baixar o Android (cerca de 1 GB) e precisa de internet. Continuar?" || exit 0
pkexec waydroid init
weston --backend=x11 --width=1024 --height=640 --socket=mcos-android >/dev/null 2>&1 &
sleep 3
export WAYLAND_DISPLAY=mcos-android
waydroid session start >/dev/null 2>&1 &
for i in $(seq 1 90); do
  waydroid status 2>/dev/null | grep -q "RUNNING" && break
  sleep 1
done
waydroid prop set persist.waydroid.multi_windows true
waydroid session stop
zenity --info --text="Android configurado em modo várias janelas."
EOF

# Liga o Android sob demanda
cat > $C/includes.chroot/usr/local/bin/mcos-android-iniciar <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if ! pgrep -x weston >/dev/null; then
  weston --backend=x11 --width=1024 --height=640 --socket=mcos-android >/dev/null 2>&1 &
  sleep 3
fi
export WAYLAND_DISPLAY=mcos-android
if ! waydroid status 2>/dev/null | grep -q "RUNNING"; then
  waydroid session start >/dev/null 2>&1 &
  for i in $(seq 1 90); do
    waydroid status 2>/dev/null | grep -q "RUNNING" && break
    sleep 1
  done
fi
EOF

# Duplo clique em .apk: instala no Android
cat > $C/includes.chroot/usr/local/bin/mcos-apk <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
apk="$1"
if ! command -v waydroid >/dev/null || [ ! -d /var/lib/waydroid/images ]; then
  zenity --error --text="O Android ainda não foi configurado. Abra 'Configurar Android' no menu."
  exit 1
fi
zenity --question --text="Instalar este APK?\nInstale apenas de fontes em que você confia." || exit 0
mcos-android-iniciar
WAYLAND_DISPLAY=mcos-android waydroid app install "$apk"
zenity --info --text="APK instalado."
EOF

cat > $C/includes.chroot/usr/share/applications/mcos-apk.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Instalar APK
Exec=mcos-apk %f
Icon=application-vnd.android.package-archive
MimeType=application/vnd.android.package-archive;
NoDisplay=true
Terminal=false
EOF

cat > $C/includes.chroot/usr/share/applications/mcos-android-config.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Configurar Android
Comment=Prepara o Android para abrir APKs
Exec=mcos-android-config
Icon=smartphone
Terminal=false
EOF

chmod +x $C/includes.chroot/usr/local/bin/*

# ---------------------------------------------------------------- build
lb build
ls -lh ./*.iso
