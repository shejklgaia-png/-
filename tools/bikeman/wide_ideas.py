"""大薙ぎの4案を撮る。写しのゲームの戦闘だけを wide_ideas.gd に差し替える。python3 wide_ideas.py 案の番号 出力.jsonl 種 [終わりの秒]"""
import os
def swap(game):
    f = game+'/bikeman_gate/bikeman_battle.gd'; s = open(f).read()
    open(f, 'w').write(s.replace('res://bikeman_gate/bikeman_arc.gd', 'res://tools/bikeman/wide_ideas.gd'))
if __name__ == '__main__': swap(os.environ['SERA_GAME'])
