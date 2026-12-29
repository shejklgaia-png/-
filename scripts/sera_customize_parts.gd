extends RefCounted
## カスタマイズ画面のパーツ一覧に並べる品目、武器の種類、検索の照合。
## 機体名と武器の種類はすべてカタログから導く。パーツを足しても、ここは直さなくてよい。
const PrototypeCatalog = preload("res://scripts/sera_prototype_catalog.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const Affixes = preload("res://scripts/sera_craft_affixes.gd")

const SLOTS: Array[String] = [
    "head", "torso", "legs", "arms", "booster", "weapon_r", "weapon_l"]
const HAND_LABELS := {"weapon_r": "右手武器", "weapon_l": "左手武器"}
const BODY: Array[String] = ["head", "torso", "arms", "legs", "booster"]
const WHOLE: Array[String] = ["head", "torso", "arms", "legs"] # これがそろえば1つの機体
# 棚の番号。仲間（カタログの KINDRED）の後ろに続く。
const OTHERS := 100
const LOOSE := 101
const STORED := 102

# 種類の呼び方の揺れ。表示名はカタログのまま、検索の時だけ言い換えを許す。
const KIND_WORDS := {
    "刀": "カタナ 日本刀 剣 ケン katana",
    "ソード": "剣 ケン ツルギ 片手剣 sword",
    "大剣": "剣 ケン ツルギ ダイケン タイケン greatsword",
    "長剣": "剣 ケン ツルギ チョウケン ナガケン ロングソード longsword",
    "ブレード": "剣 ケン ツルギ 刃 ヤイバ 片手剣 blade",
    "マチェット": "鉈 ナタ 剣 ケン machete",
    "レイピア": "細剣 剣 ケン ツルギ rapier",
    "アックス": "斧 オノ axe",
    "クロー": "爪 ツメ 鉤爪 claw",
    "ランス": "槍 ヤリ lance spear",
    "ツインブレード": "双剣 ソウケン 剣 ケン 刃 ヤイバ twin blade",
    "ナックル": "拳 コブシ 籠手 コテ 格闘 knuckle fist",
    "ポール": "棒 ボウ 杖 ツエ 長柄 ナガエ 槍 ヤリ 薙刀 ナギナタ pole staff",
    "パイルバンカー": "杭 クイ 杭打ち クイウチ パイル pile bunker",
    "ハンマー": "槌 大槌 ハンマ hammer",
    "シールド": "盾 タテ shield",
    "頭部": "頭 アタマ トウブ ヘッド head",
    "胴部": "胴 ドウブ 胴体 体 カラダ ボディ torso body",
    "胴体部": "胴部 ドウブ ドウタイブ 体 カラダ ボディ torso body",
    "脚部": "脚 足 アシ キャクブ レッグ leg",
    "腕部": "腕 ウデ ワンブ アーム arm",
    "ブースター": "背部 背中 セナカ 推進 バックパック booster",
}
const SLOT_WORDS := {
    "weapon_r": "右手 ミギテ 武器 ブキ weapon", "weapon_l": "左手 ヒダリテ 武器 ブキ weapon"}

# 名前に使う漢字の読み。変換せずに「だんこう」と打っても断鋼が見つかるようにする。
# 表にない漢字は、その漢字のままなら検索できる。
const READINGS := {
    "破": "ハ ヤブ", "損": "ソン", "旧": "キュウ", "式": "シキ", "重": "ジュウ オモ",
    "装": "ソウ", "機": "キ", "黒": "クロ コク", "鋼": "コウ ハガネ", "白": "シロ シラ ハク",
    "刃": "ジン ハ ヤイバ", "断": "ダン タツ", "裂": "レツ サケ", "雷": "ライ カミナリ",
    "翼": "ヨク ツバサ", "砕": "サイ クダ", "弦": "ゲン ツル", "灼": "シャク", "円": "エン マル",
    "弧": "コ", "双": "ソウ フタ", "噴": "フン", "牙": "ガ キバ", "晶": "ショウ",
    "鴉": "ア カラス", "瞳": "ドウ ヒトミ", "熊": "ユウ クマ", "隼": "シュン ハヤブサ",
    "骸": "ガイ ムクロ", "鉤": "コウ カギ", "繰": "ソウ クリ", "氷": "ヒョウ コオリ",
    "鍬": "シュウ クワ", "星": "セイ ホシ", "流": "リュウ ナガレ", "剛": "ゴウ",
    "燕": "エン ツバメ", "廻": "カイ マワル", "月": "ゲツ ツキ", "閃": "セン", "天": "テン アマ",
    "獅": "シ", "竜": "リュウ タツ", "塔": "トウ", "鷲": "シュウ ワシ", "豹": "ヒョウ",
    "鵬": "ホウ", "炉": "ロ", "曙": "ショ アケボノ", "衛": "エイ", "壁": "ヘキ カベ",
    "旋": "セン", "鎧": "ガイ ヨロイ", "叉": "サ マタ", "殻": "カク カラ", "峰": "ホウ ミネ",
    "冠": "カン カンムリ", "轟": "ゴウ トドロキ", "翠": "スイ ミドリ", "嵐": "ラン アラシ",
    "蒼": "ソウ アオ", "鷹": "ヨウ タカ", "陶": "トウ", "輪": "リン ワ", "紫": "シ ムラサキ", "響": "キョウ ヒビキ", "橙": "トウ ダイダイ",
    "砲": "ホウ", "兎": "ト ウサギ", "駆": "ク カケル", "拳": "ケン コブシ", "盾": "ジュン タテ", "翔": "ショウ カケル", "鱗": "リン ウロコ", "蛇": "ジャ ヘビ",
    "直": "チョク ナオ", "振": "シン フル", "鉈": "ナタ", "塹": "ザン", "折": "セツ オリ", "圧": "アツ", "鈑": "バン",
    "電": "デン", "枠": "ワク", "衝": "ショウ", "薙": "チ ナギ", "杖": "ジョウ ツエ", "突": "トツ ツク", "連": "レン ツレ",
    "丸": "ガン マル", "甲": "コウ カブト", "剣": "ケン ツルギ",
    "碍": "ガイ", "子": "シ コ", "釜": "フ カマ", "胴": "ドウ", "紅": "コウ ベニ",
    "板": "バン イタ", "巻": "カン マキ", "上": "ジョウ アゲ",
    "環": "カン ワ", "単": "タン ヒト", "眼": "ガン メ", "棘": "キョク トゲ", "尾": "ビ オ",
    "長": "チョウ ナガ", "車": "シャ クルマ", "外": "ガイ ソト", "L": "エル",
}
# 照合では読み飛ばす字：空白、改行、中黒など。
const SKIPPED := "･＿／ \n\t　・_/.．,、"
# かなの後ろなら長音（クロ-＝クロー）、それ以外なら型番の区切りとして読み飛ばす。
const DASHES := "ー-‐−ｰ－‑"
const KANA := "ヲァィゥェォャュョッーアイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン"
const CLEAR_KANA := "ウカキクケコサシスセソタチツテトハヒフヘホ"
const VOICED_KANA := "ヴガギグゲゴザジズゼゾダヂヅデドバビブベボ"
# ァィゥェォッャュョヮ。どれも1つ後ろが普通の大きさの字。
const SMALL_KANA := "ァィゥェォッャュョヮ"


## 機体の並び。全身がそろう機体を仲間の棚ごとに、最後に、そろわない「単品」と倉庫の装備。
## 1件は {"id", "name", "kin"（棚の番号）, "whole", "sets"（部位→型式）, "items"（部位→品目）}。
static func machines(selection: Dictionary = {}, owned: Array = []) -> Array[Dictionary]:
    var found: Dictionary = {} # 型式 → 部位 → 品目
    for slot in BODY:
        for item in items_for(slot, selection, []):
            if not found.has(item["set"]):
                found[item["set"]] = {}
            found[item["set"]][slot] = item
    var order: Array[String] = []
    for family in PrototypeCatalog.KINDRED:
        order.append_array(family["sets"].filter(func(id: String) -> bool: return found.has(id)))
    for id: String in found:
        if not order.has(id):
            order.append(id)
    var list: Array[Dictionary] = []
    var loose: Array[Dictionary] = []
    for id in order:
        var items: Dictionary = found[id]
        if WHOLE.all(func(slot: String) -> bool: return items.has(slot)):
            list.append(_machine(id, items["torso"]["name"], kin_of(id), items))
        else:
            for slot: String in items:
                loose.append(_machine(slot + "/" + id, items[slot]["name"], LOOSE, {slot: items[slot]}))
    list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return a["kin"] < b["kin"] or (a["kin"] == b["kin"] and order.find(a["id"]) < order.find(b["id"])))
    list.append_array(loose)
    for item: Dictionary in ranked(owned):
        list.append(_machine(item["uid"], item["name"], STORED, {item["slot"]: item}))
    return list


static func _machine(id: String, title: String, kin: int, items: Dictionary) -> Dictionary:
    var sets: Dictionary = {}
    for slot: String in items:
        sets[slot] = items[slot]["set"]
    return {"id": id, "name": title, "kin": kin, "whole": kin < LOOSE, "sets": sets, "items": items}


## 棚の番号。仲間に書いていない機体は「そのほか」。
static func kin_of(id: String) -> int:
    for i in range(PrototypeCatalog.KINDRED.size()):
        if PrototypeCatalog.KINDRED[i]["sets"].has(id):
            return i
    return OTHERS


static func kin_name(kin: int) -> String:
    return {OTHERS: "そのほか", LOOSE: "単品", STORED: "倉庫"}.get(kin,
        "") if kin >= OTHERS else str(PrototypeCatalog.KINDRED[kin]["name"])


## 倉庫の装備を、お気に入りを先に、不要品を後にして並べる。同じ印の中では、追加性能の合計が大きい順。
static func ranked(owned: Array) -> Array:
    var sorted := owned.duplicate()
    for i in range(sorted.size()):
        sorted[i]["place"] = [0 if sorted[i]["favorite"] else (2 if sorted[i]["junk"] else 1), -sorted[i]["bonus"], i]
    sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["place"] < b["place"])
    return sorted


static func slot_label(slot: String) -> String:
    return str(HAND_LABELS.get(slot, PrototypeCatalog.PART_LABELS.get(slot, slot)))


## その部位に並べる品目。先にいつでも選べるパーツ、続けて倉庫にあるUID付きの装備。
static func items_for(slot: String, selection: Dictionary, owned: Array) -> Array[Dictionary]:
    var items: Array[Dictionary] = []
    if slot == "weapon_r":
        var blades := arm_blade_item(selection)
        if not blades.is_empty():
            items.append(blades)
    for id: String in PrototypeCatalog.selectable_order(false):
        if not PrototypeCatalog.FIELD_ISSUE.has(id) and (
                str(PrototypeCatalog.PROTOTYPES[id]["slot"]) == slot):
            items.append(_item(id, selection))
    for entry: Dictionary in owned:
        var blueprint := str(entry.get("blueprint", ""))
        if not PrototypeCatalog.valid(blueprint) or (
                str(PrototypeCatalog.PROTOTYPES[blueprint]["slot"]) != slot):
            continue
        var item := _item(blueprint, selection)
        item["uid"] = str(entry.get("uid", ""))
        item["effects"] = Affixes.sanitize(entry.get("affixes", []))
        for effect: Dictionary in item["effects"]:
            item["bonus"] += int(effect["value"])
        item["extra"] = "追加性能 +%d%%" % item["bonus"] if item["bonus"] > 0 else ""
        item["favorite"] = bool(entry.get("favorite", false))
        item["junk"] = bool(entry.get("junk", false))
        items.append(item)
    return items


## 長刃腕を付けている間だけ、右手武器の先頭に出す「腕の長刃」。絵と型番は腕のものを使う。
static func arm_blade_item(selection: Dictionary) -> Dictionary:
    var blades := HandRules.arm_blade_choice(selection)
    var id := arm_blade_blueprint(blades)
    if id.is_empty():
        return {}
    return {
        "id": id, "uid": "", "slot": "weapon_r", "set": blades,
        "name": str(HandRules.TWO_HANDED[blades]), "kind": "腕部内蔵",
        "two_handed": true, "usable": true, "favorite": false, "junk": false, "bonus": 0, "extra": "",
    }


## 腕の刃の型式から、その腕の型番。腕の刃でなければ空
static func arm_blade_blueprint(set_id: String) -> String:
    var arms: Variant = HandRules.LONG_BLADE_ARMS.find_key(set_id)
    if arms != null:
        for id: String in PrototypeCatalog.selectable_order(false):
            var record: Dictionary = PrototypeCatalog.PROTOTYPES[id]
            if record["slot"] == "arms" and record["rig_set"] == arms:
                return id
    return ""


static func _item(id: String, selection: Dictionary) -> Dictionary:
    var record: Dictionary = PrototypeCatalog.PROTOTYPES[id]
    var slot := str(record["slot"])
    var set_id := str(record["rig_set"])
    var lines := PrototypeCatalog.equipment_lines(id).split("\n")
    var kind := lines[lines.size() - 1] if lines.size() > 1 else ""
    if kind == "両手武器":
        if set_id in HandRules.HAMMERS:
            kind = "ハンマー"
        elif set_id == HandRules.GREATAXE:
            kind = "アックス"
        elif HandRules.swings_greatsword(set_id):
            kind = "大剣"
    var label := str(record["name"]) if HAND_LABELS.has(slot) else lines[0]
    return {
        "id": id, "uid": "", "slot": slot, "set": set_id,
        "name": label if not label.is_empty() else kind, "kind": kind,
        "two_handed": slot == "weapon_r" and HandRules.TWO_HANDED.has(set_id),
        "usable": HandRules.can_equip(selection, slot, set_id),
        "favorite": false, "junk": false, "bonus": 0, "extra": "",
    }


## 語はすべて満たすものだけを返す。名前・種類で当たったものと、
## 説明文まで見てやっと当たったものを分け、混ぜて件数を水増ししない。
static func find(items: Array[Dictionary], query: String) -> Dictionary:
    var tokens := tokens_of(query)
    var named: Array[Dictionary] = []
    var described: Array[Dictionary] = []
    if tokens.is_empty():
        return {"named": named, "described": described}
    prepare(items, items.size())
    # 種類の名前そのものを打った時は、「両手」＋「武器」のように切り分けない。
    var kinds: Dictionary = {}
    for item in items:
        kinds[item["search"]["words"][1]] = true
    for item in items:
        var key: Dictionary = item["search"]
        if tokens.all(func(token: String) -> bool: return _hits(key, token, kinds.has(token))):
            named.append(item)
        elif tokens.all(func(token: String) -> bool:
                return _hits(key, token, kinds.has(token)) or (not kinds.has(token) and str(key["note"]).contains(token))):
            described.append(item)
    return {"named": named, "described": described}


## 照合の下準備を少しずつ済ませる。最初の1文字を打った時に画面を止めない。
static func prepare(items: Array[Dictionary], limit: int) -> void:
    for item in items:
        if limit <= 0:
            return
        if not item.has("search"):
            item["search"] = _search_key(item)
            limit -= 1


static func tokens_of(query: String) -> Array[String]:
    var tokens: Array[String] = []
    for word in query.replace("　", " ").split(" ", false):
        var token := normalize(word)
        if not token.is_empty():
            tokens.append(token)
    return tokens


## ひらがな／カタカナ、全角／半角、大文字／小文字、小さい字、記号の有無を揃える。
static func normalize(raw: String) -> String:
    var plain := ""
    for letter in raw:
        if DASHES.contains(letter):
            var last := plain.right(1)
            if last >= "ア" and last <= "ー":
                plain += "ー"
            continue
        if SKIPPED.contains(letter):
            continue
        var code := letter.unicode_at(0)
        if code == 0xFF9E or code == 0xFF9F:
            var plain_set := CLEAR_KANA if code == 0xFF9E else "ハヒフヘホ"
            var voiced := VOICED_KANA if code == 0xFF9E else "パピプペポ"
            var at := plain_set.find(plain.right(1)) if not plain.is_empty() else -1
            if at >= 0:
                plain = plain.left(-1) + voiced[at]
            continue
        if code >= 0xFF66 and code <= 0xFF9D:
            code = KANA.unicode_at(code - 0xFF66)
        elif code >= 0xFF01 and code <= 0xFF5E:
            code -= 0xFEE0
        elif code >= 0x3041 and code <= 0x3096:
            code += 0x60
        letter = String.chr(code)
        if SMALL_KANA.contains(letter):
            letter = String.chr(code + 1)
        plain += letter
    return plain.to_lower()


static func _search_key(item: Dictionary) -> Dictionary:
    var words := PackedStringArray([str(item["name"]), str(item["kind"])])
    if BODY.has(item["slot"]):
        words.append(kin_name(kin_of(item["set"])))
    words.append(str(item["set"]))
    if item["slot"] == "weapon_r":
        words.append("武装")
        if item["two_handed"]:
            words.append("両手武器")
    elif item["slot"] == "weapon_l":
        words.append("武装")
    for effect: Dictionary in item.get("effects", []):
        words.append(Affixes.EFFECT_NAMES[effect["id"]])
    words.append_array(str(KIND_WORDS.get(item["kind"], "")).split(" ", false))
    words.append_array(str(SLOT_WORDS.get(item["slot"], "")).split(" ", false))
    if item["slot"] == "weapon_r":
        words.append_array(["両手", "リョウテ"] if item["two_handed"] else ["片手", "カタテ"])
    if not str(item["uid"]).is_empty():
        words.append_array(["倉庫", "ソウコ", "製作品", "セイサク"])
        if item["favorite"]:
            words.append_array(["お気に入り"])
    for i in range(words.size()):
        words[i] = normalize(words[i])
    var letters: Array[PackedStringArray] = []
    for letter in str(item["name"]):
        if letter == "ー" and not letters.is_empty():
            # 長音は前の字に付ける。1文字だけでは読み飛ばされ、「えるほーく」でLホークが見つからない。
            var drawn := PackedStringArray()
            for form in letters[-1]:
                drawn.append(form + "ー")
            letters[-1] = drawn
            continue
        var forms := PackedStringArray([normalize(letter)])
        for reading in str(READINGS.get(letter, "")).split(" ", false):
            forms.append(normalize(reading))
        if not forms[0].is_empty():
            letters.append(forms)
    return {
        "words": words, "letters": letters,
        "code": normalize(str(item["uid"]) if item["uid"] else str(item["id"])),
        "note": normalize(str(PrototypeCatalog.PROTOTYPES[item["id"]].get("description", ""))),
    }


static func _hits(key: Dictionary, token: String, whole: bool) -> bool:
    var words: PackedStringArray = key["words"]
    # 画面に出ている名前と種類は途中からでも当てる。
    if words[0].contains(token) or words[1].contains(token):
        return true
    # 型番は頭から打った時だけ見る。「13」でWR13まで拾わない。
    if token.length() > 1 and str(key["code"]).begins_with(token):
        return true
    if _joins(words, token, whole):
        return true
    for start in range((key["letters"] as Array).size()):
        if _reads(key, start, token):
            return true
    return false


## 言い換えの語は頭から当てる（「たて」で「かたて」を拾わない）。
## 空白を入れずに「片手斧」「アイリス頭」と続けて打った時は、語に切り分ける。
static func _joins(words: PackedStringArray, token: String, whole := false) -> bool:
    for word in words:
        if word.is_empty():
            continue
        if word.begins_with(token) or (not whole and token.begins_with(word) and _joins(
                words, token.substr(word.length()))):
            return true
    return false


## 1文字ずつ、漢字そのものか読みのどれかで先へ進む。名前を読み切ったら種類の語へ続ける。
static func _reads(key: Dictionary, from: int, token: String) -> bool:
    var letters: Array[PackedStringArray] = key["letters"]
    if from >= letters.size():
        return _joins(key["words"], token)
    for form in letters[from]:
        if form.begins_with(token) or (token.begins_with(form) and _reads(
                key, from + 1, token.substr(form.length()))):
            return true
    return false
