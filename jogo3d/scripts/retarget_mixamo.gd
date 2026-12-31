class_name RetargetMixamo
extends RefCounted
## Converte animacoes do Mixamo (FBX "sem pele", esqueleto do X Bot) para o esqueleto do heroi do Tripo.
## Os dois tem os mesmos 65 ossos "mixamorig", mas as poses de descanso sao diferentes
## (o Tripo vem em pose A e com eixos proprios). Por isso a conversao e feita no espaco do mundo:
##   giro do osso no Mixamo em relacao ao descanso dele  ->  aplicado ao osso do heroi,
## com uma correcao que alinha a direcao de cada osso (pose A -> pose T) antes.
## O resultado e "assado" (bake) em Animation novas, quadro a quadro, para tocar num AnimationPlayer.

const FPS_BAKE := 30.0


static func achar(n: Node, tipo: String) -> Node:
	if n.is_class(tipo):
		return n
	for c in n.get_children():
		var r := achar(c, tipo)
		if r:
			return r
	return null


static func _transform_ate(n: Node, raiz: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var atual: Node = n
	while atual != null and atual != raiz:
		if atual is Node3D:
			t = (atual as Node3D).transform * t
		atual = atual.get_parent()
	return t


## Filho que da a direcao do osso. A mao tem 5 dedos e o peito tem pescoco e ombros:
## nesses casos usa o dedo do meio e o pescoco (antes a mao ficava sem correcao e o punho dobrava).
static func _filho_guia(sk: Skeleton3D, i: int) -> int:
	var filhos := sk.get_bone_children(i)
	if filhos.size() == 0:
		return -1
	if filhos.size() == 1:
		return filhos[0]
	for preferido in ["Middle1", "Neck", "Spine"]:
		for f in filhos:
			if sk.get_bone_name(f).ends_with(preferido):
				return f
	return -1


## modelo: raiz da cena do heroi (o no instanciado do GLB). fonte: cena do FBX do Mixamo instanciada.
## Devolve a Animation pronta para um AnimationPlayer filho do `modelo`, ou null.
static func converter(modelo: Node, fonte: Node, repetir: bool) -> Animation:
	var sk_t := achar(modelo, "Skeleton3D") as Skeleton3D
	var sk_s := achar(fonte, "Skeleton3D") as Skeleton3D
	var ap := achar(fonte, "AnimationPlayer") as AnimationPlayer
	if sk_t == null or sk_s == null or ap == null or ap.get_animation_list().is_empty():
		return null
	var anim_s := ap.get_animation(ap.get_animation_list()[0])
	var caminho_sk := str(modelo.get_path_to(sk_t))
	# transformacoes do esqueleto dentro de cada cena (o "Armature" do Tripo pode ter giro/escala)
	var a_t := _transform_ate(sk_t, modelo)
	var a_s := _transform_ate(sk_s, fonte)
	var qa_t := a_t.basis.orthonormalized().get_rotation_quaternion()
	var qa_s := a_s.basis.orthonormalized().get_rotation_quaternion()
	var n := sk_t.get_bone_count()
	# mapa de ossos pelo nome
	var mapa := PackedInt32Array()
	mapa.resize(n)
	for i in n:
		mapa[i] = sk_s.find_bone(sk_t.get_bone_name(i))
	# descansos globais (rotacao e posicao no espaco da cena)
	var rt := []
	var pt := []
	for i in n:
		var g := sk_t.get_bone_global_rest(i)
		rt.append(qa_t * g.basis.orthonormalized().get_rotation_quaternion())
		pt.append(a_t * g.origin)
	var ns := sk_s.get_bone_count()
	var rs := []
	var ps := []
	for i in ns:
		var g := sk_s.get_bone_global_rest(i)
		rs.append(qa_s * g.basis.orthonormalized().get_rotation_quaternion())
		ps.append(a_s * g.origin)
	# correcao de direcao (pose A do heroi -> pose do Mixamo)
	var corr := []
	for i in n:
		var c := Quaternion.IDENTITY
		var f := _filho_guia(sk_t, i)
		var si := mapa[i]
		if f >= 0 and si >= 0:
			var sf := mapa[f]
			if sf >= 0:
				var dt: Vector3 = (pt[f] - pt[i])
				var ds: Vector3 = (ps[sf] - ps[si])
				if dt.length() > 0.0001 and ds.length() > 0.0001:
					c = Quaternion(dt.normalized(), ds.normalized())
		corr.append(c)
	# trilhas da fonte por osso
	var tr_rot := {}
	var tr_pos := {}
	for k in anim_s.get_track_count():
		var p := str(anim_s.track_get_path(k))
		var osso := p.get_slice(":", 1)
		var idx := sk_s.find_bone(osso)
		if idx < 0:
			continue
		match anim_s.track_get_type(k):
			Animation.TYPE_ROTATION_3D:
				tr_rot[idx] = k
			Animation.TYPE_POSITION_3D:
				tr_pos[idx] = k
	var quadril_s := sk_s.find_bone("mixamorig_Hips")
	var quadril_t := sk_t.find_bone("mixamorig_Hips")
	var razao := 1.0
	if quadril_s >= 0 and quadril_t >= 0 and absf(ps[quadril_s].y) > 0.0001:
		razao = pt[quadril_t].y / ps[quadril_s].y
	# animacao nova
	var nova := Animation.new()
	nova.length = anim_s.length
	nova.loop_mode = Animation.LOOP_LINEAR if repetir else Animation.LOOP_NONE
	var trilhas := PackedInt32Array()
	trilhas.resize(n)
	for i in n:
		if mapa[i] < 0:
			trilhas[i] = -1
			continue
		var t := nova.add_track(Animation.TYPE_ROTATION_3D)
		nova.track_set_path(t, NodePath(caminho_sk + ":" + sk_t.get_bone_name(i)))
		trilhas[i] = t
	var trilha_quadril := -1
	if quadril_t >= 0:
		trilha_quadril = nova.add_track(Animation.TYPE_POSITION_3D)
		nova.track_set_path(trilha_quadril, NodePath(caminho_sk + ":" + sk_t.get_bone_name(quadril_t)))
	var inv_a_t := a_t.affine_inverse()
	var quadros := int(ceil(anim_s.length * FPS_BAKE))
	for q in quadros + 1:
		var tempo := minf(q / FPS_BAKE, anim_s.length)
		# poses globais animadas da fonte
		var gs := []
		gs.resize(ns)
		for i in ns:
			var local := sk_s.get_bone_rest(i).basis.get_rotation_quaternion()
			if tr_rot.has(i):
				local = anim_s.rotation_track_interpolate(tr_rot[i], tempo)
			var pai := sk_s.get_bone_parent(i)
			gs[i] = (gs[pai] if pai >= 0 else qa_s) * local
		# poses do heroi
		var gt_sk := []
		gt_sk.resize(n)
		for i in n:
			var si := mapa[i]
			var g_mundo: Quaternion
			if si >= 0:
				var d: Quaternion = gs[si] * rs[si].inverse()
				g_mundo = d * corr[i] * rt[i]
			else:
				g_mundo = rt[i]
			gt_sk[i] = qa_t.inverse() * g_mundo
		for i in n:
			if trilhas[i] < 0:
				continue
			var pai := sk_t.get_bone_parent(i)
			var l: Quaternion = (gt_sk[pai].inverse() * gt_sk[i]) if pai >= 0 else gt_sk[i]
			nova.rotation_track_insert_key(trilhas[i], tempo, l.normalized())
		if trilha_quadril >= 0 and tr_pos.has(quadril_s):
			var p_s: Vector3 = a_s * anim_s.position_track_interpolate(tr_pos[quadril_s], tempo)
			var delta: Vector3 = (p_s - ps[quadril_s]) * razao
			nova.position_track_insert_key(trilha_quadril, tempo, inv_a_t * (pt[quadril_t] + delta))
	return nova
