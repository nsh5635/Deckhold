# go.sh <folder> <shot>   NOW=1: the game as it is
[ -z "$NOW" ] && export LOOK=/root/trial/look.gd
cd /home/claude/deckhold/table; HOME=/root timeout 110 xvfb-run -a -s "-screen 0 880x1912x24" /root/gd/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-driver opengl3 --resolution 880x1912 -s /root/trial/clean.gd -- $1 $2 2>&1 | grep -A4 "SCRIPT ERROR\|SHADER ERROR\|Parse Error\|^ *[0-9]* |" | head -30
