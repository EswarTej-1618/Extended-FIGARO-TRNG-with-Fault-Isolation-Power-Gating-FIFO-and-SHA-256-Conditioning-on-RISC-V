# ============================================================================
# Dracula Dark Theme - Full Application Script for Vivado 2024.2
# ============================================================================
# This script applies Dracula-inspired dark colors to ALL remaining
# light-background areas in Vivado that the .xmltheme file doesn't cover.
#
# Usage: In Vivado Tcl Console, run:
#   source C:/Users/VLSI/Desktop/TRNG/scripts/apply_dracula_theme.tcl
#
# After running, go to Tools > Settings > Colors and click Apply/OK
# to finalize any changes, then restart Vivado.
# ============================================================================

puts "============================================"
puts " Applying Dracula Dark Theme to Vivado..."
puts "============================================"

# --- Dracula Color Palette ---
# Background:  #282a36
# Current Line: #44475a
# Foreground:  #f8f8f2
# Comment:     #6272a4
# Cyan:        #8be9fd
# Green:       #50fa7b
# Orange:      #ffb86c
# Pink:        #ff79c6
# Purple:      #bd93f9
# Red:         #ff5555
# Yellow:      #f1fa8c

# --- Fix remaining white backgrounds ---
# AIE Array
set_property COLOR.AIE_ARRAY_BACKGROUND {#282a36} [current_fileset]  2>/dev/null

# Block Design (IP Integrator) - RSB colors
set_property COLOR.RSB_BACKGROUND {#282a36} [current_fileset] 2>/dev/null
set_property COLOR.RSB_INSTANCE_TEXT {#f8f8f2} [current_fileset] 2>/dev/null
set_property COLOR.RSB_INSTANCE_NO_GRADIENT_FILL {#44475a} [current_fileset] 2>/dev/null
set_property COLOR.RSB_INSTANCE_BORDER {#6272a4} [current_fileset] 2>/dev/null
set_property COLOR.RSB_HIERARCHY_FILL {#44475a} [current_fileset] 2>/dev/null
set_property COLOR.RSB_EXPANDED_HIERARCHY_FILL {#383a4a} [current_fileset] 2>/dev/null
set_property COLOR.RSB_NET {#50fa7b} [current_fileset] 2>/dev/null
set_property COLOR.RSB_BUS {#8be9fd} [current_fileset] 2>/dev/null
set_property COLOR.RSB_PORT {#f8f8f2} [current_fileset] 2>/dev/null
set_property COLOR.RSB_PORT_FILL {#6272a4} [current_fileset] 2>/dev/null
set_property COLOR.RSB_PORT_TEXT {#f8f8f2} [current_fileset] 2>/dev/null
set_property COLOR.RSB_PIN_TEXT {#f8f8f2} [current_fileset] 2>/dev/null
set_property COLOR.RSB_COMMENT_TEXT {#6272a4} [current_fileset] 2>/dev/null
set_property COLOR.RSB_COMMENT_BORDER {#6272a4} [current_fileset] 2>/dev/null
set_property COLOR.RSB_CLOCK_NET {#bd93f9} [current_fileset] 2>/dev/null
set_property COLOR.RSB_DATA_NET {#50fa7b} [current_fileset] 2>/dev/null
set_property COLOR.RSB_RESET_NET {#ff5555} [current_fileset] 2>/dev/null
set_property COLOR.RSB_CLOCK_ENABLE_NET {#ffb86c} [current_fileset] 2>/dev/null
set_property COLOR.RSB_INTERRUPT_NET {#ff79c6} [current_fileset] 2>/dev/null
set_property COLOR.RSB_INTERFACE_PORT {#8be9fd} [current_fileset] 2>/dev/null
set_property COLOR.RSB_INTERFACE_PORT_FILL {#44475a} [current_fileset] 2>/dev/null
set_property COLOR.RSB_INTERFACE_CONNECTION {#8be9fd} [current_fileset] 2>/dev/null
set_property COLOR.RSB_AXI4MM_CONNECTION {#bd93f9} [current_fileset] 2>/dev/null
set_property COLOR.RSB_AXI4LITE_CONNECTION {#8be9fd} [current_fileset] 2>/dev/null
set_property COLOR.RSB_AXI4STREAM_CONNECTION {#50fa7b} [current_fileset] 2>/dev/null
set_property COLOR.RSB_AXI3_CONNECTION {#ffb86c} [current_fileset] 2>/dev/null

# VSI System View colors
set_property COLOR.VSI_SYS_BACKGROUND {#282a36} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_INSTANCE_FILL {#44475a} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_INSTANCE_BORDER {#6272a4} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_INSTANCE_TEXT {#f8f8f2} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_HIERARCHY_FILL {#44475a} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_EXPANDED_HIERARCHY_FILL {#383a4a} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_NET {#50fa7b} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_BUS {#8be9fd} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_PORT {#f8f8f2} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_PORT_FILL {#6272a4} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_PORT_TEXT {#f8f8f2} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_PIN_TEXT {#f8f8f2} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_COMMENT_TEXT {#6272a4} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_COMMENT_BORDER {#6272a4} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_CLOCK_NET {#bd93f9} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_DATA_NET {#50fa7b} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_RESET_NET {#ff5555} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_CLOCK_ENABLE_NET {#ffb86c} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_INTERRUPT_NET {#ff79c6} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_INTERFACE_PORT {#8be9fd} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_INTERFACE_PORT_FILL {#44475a} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_INTERFACE_CONNECTION {#8be9fd} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_AXI4MM_CONNECTION {#bd93f9} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_AXI4LITE_CONNECTION {#8be9fd} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_AXI4STREAM_CONNECTION {#50fa7b} [current_fileset] 2>/dev/null
set_property COLOR.VSI_SYS_AXI3_CONNECTION {#ffb86c} [current_fileset] 2>/dev/null

# Window background
set_property COLOR.WINDOW_BACKGROUND {#282a36} [current_fileset] 2>/dev/null
set_property COLOR.WINDOW_FOREGROUND {#f8f8f2} [current_fileset] 2>/dev/null

puts ""
puts "============================================"
puts " Dracula theme applied!"
puts " Please restart Vivado for full effect."
puts "============================================"
