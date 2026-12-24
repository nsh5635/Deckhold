n=$1; cd /tmp/rig; python3 arm.py $n 2>&1 | grep -A6 Trace; python3 dress.py $n out 2>&1 | grep -A8 Trace; python3 look.py $n lk_$n.jpg ${2:-25} 2>&1 | grep Error; true
