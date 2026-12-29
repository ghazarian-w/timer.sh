#!/bin/bash

#Launch video sorting or restart whatever is already launched

pkill -f mpv ; pkill -f Lecturevids.sh ; pkill -f Trieur ; Lecturevids.sh -n &
