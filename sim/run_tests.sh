#!/bin/sh
# Requires Icarus Verilog (iverilog/vvp). Run from the sim/ folder.
SRC="../src"
cp ../mem/*.mem . 2>/dev/null           # sprite ROM files for the render tests
CORE="$SRC/game_core.v $SRC/session_ctrl.v $SRC/player_data.v $SRC/scoreboard.v $SRC/bin2bcd_seq.v $SRC/lfsr_rng.v $SRC/collision_detect.v $SRC/stage_mgr.v $SRC/event_mgr.v $SRC/player_ctrl.v $SRC/platform_mgr.v $SRC/powerup_mgr.v $SRC/hazard_mgr.v $SRC/hp_score_mgr.v $SRC/difficulty.v"
iverilog -g2012 -o ses.vvp tb_session.v $CORE && vvp ses.vvp            # menus, names, turns, scoreboard, pause/resume, new game
iverilog -g2012 -o dir.vvp tb_directed.v $CORE && vvp dir.vvp          # damage, items, stages, wind, pause
iverilog -g2012 -o prog.vvp tb_progress.v $SRC/difficulty.v $SRC/platform_mgr.v $SRC/event_mgr.v $SRC/collision_detect.v && vvp prog.vvp   # difficulty scaling: platform gaps, event stacking, spawn rates
iverilog -g2012 -o acc.vvp tb_accel.v $SRC/accel_spi.v $SRC/tilt_ctrl.v && vvp acc.vvp   # accelerometer + tilt control
iverilog -g2012 -o core.vvp tb_core.v $CORE && vvp core.vvp            # bot plays 30000 frames (slow, ~2 min)
# slow (minutes): full top level to .ppm frames
# iverilog -g2012 -o scr.vvp tb_screens.v $SRC/*.v -s tb_screens && vvp scr.vvp
