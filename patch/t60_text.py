"""Rush 的 zh-tw.tsv（Ming 譯文）→ T60 版：名稱改用核心 c12z 的譯名，補魔改新增台詞。

用法: python -I t60_text.py 原表.tsv 輸出.tsv [zh|ui]；apply.py 直接呼叫 zh()、ui()
名稱對照依日文版 ROM 名稱表（02:ACE8 單位、02:AEA6 招式、02:B0D9 物品、02:AB66 字串）解出的日文，
對核心翻譯表的 name/tech 條目；核心沒有的名稱（ゼラ、ゾフト、ラクト）保留 Rush 原譯。
"""
import sys

# 名稱條目：key → 核心譯名
NAME = {
    'unit:0x03': '芽菜人', 'unit:0x12': '阿普魯', 'unit:0x1A': '斯特羅布', 'unit:0x1C': '戈曼',
    'unit:0x1D': '阿普里科', 'unit:0x20': '阿波加', 'unit:0x24': '邁馬', 'unit:0x25': '古魯',
    'unit:0x29': '阿斯', 'unit:0x2B': '巴特', 'unit:0x2C': '馬里根', 'unit:0x2D': '讓',
    'unit:0x2E': '契士', 'unit:0x30': '穆斯', 'unit:0x34': '界王', 'unit:0x54': '卡魯科',
    'string:10': '邁馬', 'string:12': '卡魯科', 'string:15': '占卜婆婆',
    'object:0': '天神', 'object:3': '波波先生', 'object:5': '界王', 'object:9': '蘭琪',
    'object:11': '占卜婆婆', 'object:15': '波倫加', 'object:20': '月亮尾巴', 'object:21': '巴布魯斯',
    'object:27': '蘭琪',
    'object:33': '一星珠', 'object:34': '二星珠', 'object:35': '三星珠', 'object:36': '四星珠',
    'object:37': '五星珠', 'object:38': '六星珠', 'object:39': '七星珠',
    'attack:6': '魔光炮', 'attack:7': '魔光炮', 'attack:8': '魔光炮', 'attack:58': '魔光炮',
    'attack:9': '魔貫光殺炮', 'attack:11': '力量提升', 'attack:20': '氣功炮', 'attack:29': '伽力克炮',
    'attack:30': '人造月亮', 'attack:31': '閃光彈', 'attack:32': '能量炮', 'attack:35': '念力',
    'attack:38': '抹消炮', 'attack:39': '奇跡攻擊', 'attack:40': '馬赫攻擊', 'attack:42': '分離十字斬',
    'attack:43': '粉碎球', 'attack:46': '身體交換', 'attack:47': '極限爆發', 'attack:48': '弗力札切割',
    'attack:52': '界王拳·龜派氣功', 'attack:53': '元氣彈', 'attack:54': '超賽變身',
    'attack:63': '惑星爆裂波', 'attack:64': '戰鬥修行', 'attack:65': '速度·力量修行',
    'attack:66': '攻擊·防禦修行', 'attack:67': '氣力修行',
}
# 句中名稱（只換不會誤中其他詞的）
SUB = [('麥伊瑪', '邁馬'), ('格魯特', '古魯'), ('巴達', '巴特'), ('吉斯', '契士'), ('卡爾克', '卡魯科'),
       ('拉琪', '蘭琪'), ('波路亞', '波倫加'), ('魔貫光殺砲', '魔貫光殺炮'), ('魔光砲', '魔光炮'),
       ('氣功砲', '氣功炮'), ('吉力克砲', '伽力克炮'), ('能量球', '人造月亮'), ('發光彈', '閃光彈'),
       ('能量砲', '能量炮'), ('念動力', '念力'), ('消除砲', '抹消炮'), ('音速攻擊', '馬赫攻擊'),
       ('爆炸球', '粉碎球'), ('交換身體', '身體交換'), ('德拉丘光束', '極限爆發'), ('弗力札切割刃', '弗力札切割'),
       ('氣勢修業', '氣力修行'), ('元氣玉', '元氣彈'), ('修業', '修行'), ('卡牌', '卡片'),
       ('}星球', '}星珠')]
# 魔改改寫／新增的台詞（核心 c12z 的中文）
SET = {
    # 招式 63（弗力札；原版 63/64 名稱同為「戰鬥修行」）2026-12-11 使用者定名「惑星爆裂波」，字幕訊息 60（只有招式 63 經 1D:8E3A 用到）一併改
    'battle:60': '{name:1}的\\n惑星爆裂波！{auto}',
    'battle:151': '{name:1}對敵方全員\\n進行個別攻擊。\\n向{name:2}發動攻擊！！{auto}',
}
ADD = [
    ('battle:496', '「唔……哇——\\n啊———！！」{auto}', 'T60 達爾變身吶喊（07:FE80）'),
    ('battle:497', '我是在地球長大的賽亞人\\n——孫悟空！！！', 'T60 悟空變身原野頁（07:FE60）'),
    ('battle:499', '「唔……\\n哇啊啊啊——！！」', 'T60 悟空變身吶喊（07:FE04）'),
    ('battle:500', '「呀啊—啊——！！！」', 'T60 悟空變身吶喊（07:FE20）'),
    ('battle:501', '我就是來自地球的超級\\n賽亞人——孫悟空！！！{auto}', 'T60 悟空變身氣場頁（07:FEA0）'),
    ('battle:503', '{name:1}的\\n界王拳·龜派氣功！！{auto}', 'T60 無倍數界王拳·龜派氣功（07:FE40）'),
    # 2026-12-14 使用者指定：我方弗力札戰後變身，訊息 103「被打倒了」改依形態（rush_port\fix_frzcap.py，05:A4B6→23:9780）
    ('battle:504', '弗力札\\n變身成第二型態了！', 'T60 弗力札第一次變身（35→36）'),
    ('battle:505', '弗力札\\n變身成第三型態了！', 'T60 弗力札第二次變身（36→37）'),
    ('battle:506', '弗力札\\n變身成最終型態了！', 'T60 弗力札第三次變身（37→38）'),
]


def zh(text):
    lines = text.split('\n')
    out, seen, nsub = [], set(), 0
    for ln in lines:
        if not ln or ln.startswith('#') or ln.startswith('key\t'):
            out.append(ln)
            continue
        f = ln.split('\t')
        k = f[0]
        seen.add(k)
        if k in NAME:
            f[1] = NAME[k]
        elif k in SET:
            f[1] = SET[k]
        elif not k.startswith(('unit:', 'attack:', 'object:')):
            t = f[1]
            for a, b in SUB:
                t = t.replace(a, b)
            if t != f[1]:
                nsub += 1
            f[1] = t
        out.append('\t'.join(f))
    assert not set(NAME) - seen, set(NAME) - seen
    assert not set(SET) - seen
    for k, v, note in ADD:
        assert k not in seen
        while out and out[-1] == '':
            out.pop()
        out.append('\t'.join([k, v, note]))
    out.insert(1, '# T60 版修改（2026-12-09）：名稱改用 RetroArch 核心 c12z 的譯名，補魔改新增台詞 battle:496-506；其餘為原譯文。')
    return '\n'.join(out) + '\n'


def hk(text):
    """zh-hk：只補魔改新增台詞（譯名維持香港譯文）。"""
    out = text.rstrip('\n').split('\n')
    seen = {ln.split('\t')[0] for ln in out}
    for k, v, note in ADD:
        assert k not in seen
        out.append('\t'.join([k, v, note]))
    out.insert(1, '# T60 版修改：補魔改新增台詞 battle:496-506（與 zh-tw 相同）。')
    return '\n'.join(out) + '\n'


def ui(text):
    lines = text.replace('卡牌', '卡片').replace('修業', '修行').split('\n')
    lines.insert(1, '# T60 版修改（2026-12-09）：「卡牌」→「卡片」、「修業」→「修行」，與 RetroArch 核心 c12z 一致。')
    return '\n'.join(lines)


if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    kind = sys.argv[3] if len(sys.argv) > 3 else 'zh'
    t = open(src, encoding='utf-8').read()
    open(dst, 'w', encoding='utf-8', newline='\n').write(zh(t) if kind == 'zh' else ui(t))
