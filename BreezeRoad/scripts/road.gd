extends Node
## 끝없이 이어지는 길의 수학. u = 앞으로 간 거리(m), d = 길 중심에서 옆으로 떨어진 거리(m).
## 모든 값이 u 의 함수라서 길을 아무리 멀리 가도 이어지고, 메모리에 쌓이지 않는다.

const HALF := 3.0            ## 도로 반폭
const REGION_LEN := 960.0    ## 한 풍경의 길이
const BLEND := 200.0         ## 풍경이 바뀌는 구간
const SEA := -15.0
const CHUNK := 48.0

const REGIONS: Array[Dictionary] = [
	{"id": "village", "name": "벚꽃 마을", "sub": "꽃잎이 먼저 마중 나온 골목", "g1": Color("7fae52"), "g2": Color("b6cc6c"), "scatter": Color("ffc4d2"), "amount": 0.42, "film": 0.12, "brick": 1.0},
	{"id": "coast", "name": "바닷가 언덕길", "sub": "소금기 머금은 바람이 분다", "g1": Color("6fa552"), "g2": Color("a8c766"), "scatter": Color("d8c79a"), "amount": 0.05, "film": 0.10, "brick": 0.0},
	{"id": "field", "name": "해바라기 들판", "sub": "모두 같은 쪽을 보고 있어", "g1": Color("93ad47"), "g2": Color("d0c65c"), "scatter": Color("f0c95a"), "amount": 0.07, "film": 0.05, "brick": 0.0},
	{"id": "forest", "name": "단풍 숲길", "sub": "바스락, 가을을 밟는 소리", "g1": Color("a08a45"), "g2": Color("c79a4c"), "scatter": Color("e2843c"), "amount": 0.50, "film": 0.10, "brick": 0.0},
	{"id": "snow", "name": "눈 내리는 마을", "sub": "창문마다 켜진 노란 불빛", "g1": Color("dfe8f4"), "g2": Color("f3f6fb"), "scatter": Color("eaf0f9"), "amount": 0.0, "film": 0.62, "brick": 0.6},
]

var ph := PackedFloat64Array([0.0, 1.3, 2.1, 0.4, 3.0, 5.0])
var noise := FastNoiseLite.new()
var origin_x := 0.0
var origin_u := 0.0
var start_region := 0


func _ready() -> void:
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	reseed(20261225)


func reseed(s: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = s
	for i in ph.size():
		ph[i] = r.randf() * TAU
	noise.seed = s & 0xffff


func cx(u: float) -> float:
	return 38.0 * sin(u * 0.0110 + ph[0]) + 13.0 * sin(u * 0.0263 + ph[1]) + 58.0 * sin(u * 0.0041 + ph[2])


func cx1(u: float) -> float:
	return 0.418 * cos(u * 0.0110 + ph[0]) + 0.3419 * cos(u * 0.0263 + ph[1]) + 0.2378 * cos(u * 0.0041 + ph[2])


func cx2(u: float) -> float:
	return -0.004598 * sin(u * 0.0110 + ph[0]) - 0.008992 * sin(u * 0.0263 + ph[1]) - 0.000975 * sin(u * 0.0041 + ph[2])


func _hills(u: float) -> float:
	return 6.5 * sin(u * 0.0083 + ph[3]) + 2.4 * sin(u * 0.0197 + ph[4]) + 4.0 * sin(u * 0.0031 + ph[5])


func cy(u: float) -> float:
	var c := region_weight(u, 1)
	var h := _hills(u)
	return lerpf(h, SEA + 8.5 + h * 0.28, c) if c > 0.0 else h


func cy1(u: float) -> float:
	return (cy(u + 0.5) - cy(u - 0.5))


func sec(u: float) -> float:
	var s := cx1(u)
	return sqrt(1.0 + s * s)


## 풍경 번호, 다음 풍경 번호, 섞인 정도
func region_mix(u: float) -> Vector3:
	var k := floorf(u / REGION_LEN)
	var f := u - k * REGION_LEN
	var i := posmod(int(k) + start_region, 5)
	var t := smoothstep(REGION_LEN - BLEND, REGION_LEN, f)
	return Vector3(i, (i + 1) % 5, t)


func region_at(u: float) -> int:
	var m := region_mix(u)
	return int(m.x) if m.z < 0.5 else int(m.y)


func region_weight(u: float, idx: int) -> float:
	var m := region_mix(u)
	var w := 0.0
	if int(m.x) == idx: w += 1.0 - m.z
	if int(m.y) == idx: w += m.z
	return w


func _profile(i: int, u: float, d: float, y: float) -> float:
	var a := absf(d)
	var n := noise.get_noise_2d(d, u)
	match i:
		0: return n * 1.4 * smoothstep(16.0, 40.0, a) + smoothstep(34.0, 190.0, a) * (17.0 + 16.0 * n)
		1:
			if d > 0.0: return (SEA - 3.6 - y) * smoothstep(5.5, 44.0, d) + n * 1.8 * smoothstep(6.0, 20.0, d)
			return smoothstep(5.0, 90.0, a) * 15.0 + n * 5.0 * smoothstep(8.0, 45.0, a)
		2: return n * 3.4 * smoothstep(6.0, 50.0, a) + smoothstep(70.0, 260.0, a) * (12.0 + 12.0 * n)
		3: return smoothstep(4.2, 34.0, a) * 5.5 + n * 4.2 * smoothstep(5.0, 26.0, a) + smoothstep(50.0, 230.0, a) * 26.0
		_: return n * 1.3 * smoothstep(15.0, 40.0, a) + smoothstep(40.0, 210.0, a) * (32.0 + 26.0 * n)


## 땅 높이 (절대 높이)
func ground(u: float, d: float) -> float:
	var y := cy(u)
	var m := region_mix(u)
	var h := _profile(int(m.x), u, d, y)
	if m.z > 0.0: h = lerpf(h, _profile(int(m.y), u, d, y), m.z)
	var near := smoothstep(3.3, 8.0, absf(d))
	return y - 0.05 + h * near


## 월드 좌표 (원점 이동 반영)
func to_world(u: float, d: float, y: float) -> Vector3:
	return Vector3(cx(u) + d * sec(u) - origin_x, y, -(u - origin_u))


func heading(u: float) -> float:
	return -atan(cx1(u))
