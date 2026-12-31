## 2027-01-01 v972 | ドレッドノート戦「BREACH ENGINE」を部位破壊に連動

- 指示「曲に展開を作って、部位破壊の進行に合わせて変える」。本編のmainに反映し、APKはまとめ配信に回す了承あり。
- 174 BPMの「BREACH ENGINE」を再編曲。各24小節の48 kHzステレオOggを6本と、撃破用の4.72秒を追加。共通曲の素材、効果音、HP、技、破壊の条件は維持。
- 通常とハードで共通。開戦は armor、1か所目が前脚なら foreleg、鋤なら spade。2か所で crossfire、3か所で overdrive、4か所で breach。どの順でも、壊した数が変わるまで同じ区間が続く。
- renso_battle.gd の破壊確定後に Parts.ALL の4部位を数える。単なるよろけ、耐久減少、盾、子機、経過時間、HPだけでは進めない。撃破時は予約を含めて止め、fall を一度だけ流す。敗北時は停止。再出撃は最初から。
- renso_music.gd で AudioStreamInteractive の次小節頭に切り替え、1/16拍だけ重ねる。同じ小節での追加破壊は新しい段階を予約。既存BGM設定と -8 dB を維持。区間の読み込み失敗時は従来曲に戻す。
- 参照は v940 の前脚追加、v966 の戦闘調整、v970 のSE、v806 の重機曲、および SERA_knowledge の game_settings/current.md と 2026-12-30-18-references-manual-bittaran-se81。SEとBGMを分離し、破壊音や警報は曲に混ぜない。実際の破壊部位は renso_parts.gd に合わせた。Godot 4.7 の modules/interactive_music/audio_stream_interactive.cpp で小節予約と上書きの挙動を確認。
- 7音源と、前脚先行・鋤先行の試聴編集を確認。実装差分を手読み。ゲームの起動、実機での切替、同時再生時の音量・負荷は未確認。
- まとめ配信待ち：APK｜旧防衛線・ドレッドノート戦のBGM｜renso_gate/music/ の7音源と再生処理。体験版の再配布は含まない。
