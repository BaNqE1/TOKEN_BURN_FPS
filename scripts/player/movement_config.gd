extends Resource
## 移動の数値。data/movement.tres をGodotで開くと、画面から変更できる。

@export_group("速度 (m/s)")
@export var walk_speed := 4.0
@export var sprint_speed := 6.2
@export var crouch_speed := 2.0
@export var ads_speed := 2.4
## 左右移動の倍率。歩き・しゃがみ・ADSに効く(ダッシュには効かない)
@export var strafe_scale := 1.15

@export_group("加速 (秒)")
@export var accel_time := 0.1
@export var sprint_accel_time := 0.2
@export var stop_time := 0.08

@export_group("ジャンプ")
@export var gravity := 18.0
@export var jump_height := 0.5
@export var air_accel := 2.0
## 止まった状態からのジャンプでも、この速さまでは前へ出られる(段差に登るため)
@export var air_nudge_speed := 1.5
@export var air_nudge_accel := 12.0
@export var landing_slow_time := 0.25
@export var landing_slow_factor := 0.6

@export_group("スライディング")
@export var slide_time := 0.75
@export var slide_start_speed := 7.8
@export var slide_end_speed := 3.0
@export var slide_cooldown := 1.2
@export var slide_min_speed := 5.0

@export_group("リーン")
@export var lean_time := 0.13
@export var lean_angle_deg := 35.0
@export var lean_hip_shift := 0.1
@export var lean_camera_roll_deg := 10.0

@export_group("乗り越え")
@export var vault_time := 0.4
@export var vault_min_height := 0.45
@export var vault_max_height := 1.35
@export var vault_reach := 0.7
@export var vault_max_thickness := 0.9
@export var vault_max_angle_deg := 50.0
@export var vault_exit_speed := 3.0

@export_group("姿勢")
@export var stand_eye := 1.65
@export var crouch_eye := 1.05
@export var slide_eye := 0.85
@export var stance_time := 0.14

@export_group("撃てない時間 (秒)")
@export var sprint_to_fire := 0.18
@export var slide_to_fire := 0.3
