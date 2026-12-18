import sys, pathlib
root = pathlib.Path(sys.argv[1])

def edit(rel, pairs):
    p = root / rel
    s = p.read_text(encoding="utf-8")
    for old, new in pairs:
        if s.count(old) != 1:
            sys.exit(f"[patch 失敗] {rel} 找不到唯一的錨點:\n{old[:80]}")
        s = s.replace(old, new)
    p.write_text(s, encoding="utf-8", newline="")

edit("crates/ssd-catalogue/src/characters.rs", [
("/// The table of level caps (bank 3)",
 "/// Party extension: character ids 12, 13, 14 as `(unit id, level cap)` (12 = 0x54, 13 = 0x38 Frieza, 14 = 0x31 Ginyu).\n"
 "const EXTRA_CHARACTERS: [(u8, u8); 3] = [(0x54, 48), (0x38, 48), (0x31, 48)];\n\n"
 "/// T60: the level tables of Frieza (13) and Ginyu (14) live in bank 23 ($23:8400, $23:8700; 48 rows of 11 bytes, the\n"
 "/// original's row layout). Not there, or not shaped like one (first EXP not 0, EXP going down): the empty table as before.\n"
 "fn extra_levels(rom: RomView<'_>, extra: usize) -> Vec<LevelRow> {\n"
 "    let at: u32 = match extra {\n"
 "        1 => 0x23_8400,\n"
 "        2 => 0x23_8700,\n"
 "        _ => return Vec::new(),\n"
 "    };\n"
 "    let Ok(bytes) = rom.slice(at, 48 * LEVEL_ROW) else { return Vec::new() };\n"
 "    let rows: Vec<LevelRow> = bytes\n"
 "        .as_chunks::<LEVEL_ROW>()\n"
 "        .0\n"
 "        .iter()\n"
 "        .zip(1_u8..)\n"
 "        .map(|(row, level)| LevelRow::parse(level, row))\n"
 "        .collect();\n"
 "    let sane = rows.first().is_some_and(|row| row.exp_start == 0)\n"
 "        && rows.windows(2).all(|pair| pair[0].exp_start <= pair[1].exp_start);\n"
 "    if sane { rows } else { Vec::new() }\n"
 "}\n\n"
 "/// The table of level caps (bank 3)"),
("    Ok(characters)\n}\n\n#[cfg(test)]",
 """    for (extra, &(unit_id, level_cap)) in EXTRA_CHARACTERS.iter().enumerate() {
        let id = count + u32::try_from(extra).expect("a few extras");
        let id8 = u8::try_from(id).expect("a dozen characters and a few");
        characters.push(Character {
            id: id8,
            name: table_name(rom, d::STRING_POINTERS, id)?,
            unit_id,
            levels: extra_levels(rom, extra),
            fixed_stats_unit: Some(unit_id),
            level_cap,
        });
    }
    Ok(characters)
}

#[cfg(test)]"""),
("assert_eq!(characters.len(), 12);", "assert_eq!(characters.len(), 15);"),
])

edit("crates/ssd-catalogue/src/menus.rs", [
("const CHARACTER_FACES: [Option<u8>; 12] = [", "const CHARACTER_FACES: [Option<u8>; 15] = ["),
("    Some(0x61),\n];", "    Some(0x61),\n    None,\n    Some(0x38),\n    Some(0x31),\n];"),
])

p = root / "translations/zh-tw/zh-tw.tsv"
s = p.read_text(encoding="utf-8")
for k, v in (("13", "弗力札"), ("14", "基紐")):
    old = f"string:{k}\t卜卦婆婆\tnames_strings:{k} override"
    if s.count(old) != 1:
        sys.exit(f"[patch 失敗] tsv 找不到 string:{k}")
    s = s.replace(old, f"string:{k}\t{v}\tnames_strings:{k} override")
old = "object:24\t海龜\tnames_objects:24 override"
if s.count(old) == 1:                     # rc2；v1.0.1 起上游已改為青蛙
    s = s.replace(old, "object:24\t青蛙\tnames_objects:24 override")
elif "object:24\t青蛙" not in s:
    sys.exit("[patch 失敗] tsv 找不到 object:24")
# 全遊戲「飛里沙」統一為「弗力札」（字數相同，不影響版面）
s = s.replace("飛里沙", "弗力札")
# 全遊戲「樂平」統一為「飲茶」（同為兩字，不影響版面）
assert s.count("樂平") == 6, s.count("樂平")
s = s.replace("樂平", "飲茶")
# 開場致謝頁：保留原字樣，下方加上第二組致謝（三行以內，每行最多 16 格，這裡取 15 格以內）
old = "str3:0x3E\t　　　　　　　　台式中文化\\n　　　Ｂｙ　Ｍｉｎｇ　Ｌｉｕ\tk3:62 split"
if s.count(old) != 1:
    sys.exit("[patch 失敗] tsv 找不到開場致謝 str3:0x3E")
s = s.replace(old, "str3:0x3E\t台式中文化，ＢｙＭｉｎｇＬｉｕ\\n魔改歡樂基紐、弗力札版，\\n　　　　　　ＢｙＡｃｈＬｅｅ\tk3:62 split")
p.write_text(s, encoding="utf-8", newline="")

edit("crates/ssd-catalogue/src/art.rs", [
("const SECOND_FACE_PICTURES: [u8; 5] = [0x09, 0x0A, 0x0C, 0x50, 0x61];",
 "const SECOND_FACE_PICTURES: [u8; 7] = [0x09, 0x0A, 0x0C, 0x50, 0x61, 0x38, 0x31];"),
])

# 弗力札(0x38)、基紐(0x31) 的角落頭像：原本一律套用物件 28（悟空）的調色盤 → 顏色錯誤。
# 改用 bank 09 中與其圖組相符的調色盤（弗力札 09:D300：白底紫頂；基紐 09:E300（使用者挑選））
edit("crates/ssd-catalogue/src/art.rs", [
("""    let palette =
        rom.pointer(d::OBJECT_PORTRAIT_PALETTES + 2 * u32::from(palette_object), PALETTE_BANK)?;
    let half = u8::from(SECOND_FACE_PICTURES.contains(&face));""",
"""    let palette = match face {
        0x38 => 0x09_D300,
        0x31 => 0x09_E300,
        _ => rom.pointer(d::OBJECT_PORTRAIT_PALETTES + 2 * u32::from(palette_object), PALETTE_BANK)?,
    };
    let half = u8::from(SECOND_FACE_PICTURES.contains(&face));"""),
])

edit("crates/ssd-menus/src/screens.rs", [
("""fn party(list: &mut DrawList, view: &MenuView) {
    let (width, _) = list.canvas_size();""",
"""fn party(list: &mut DrawList, view: &MenuView) {
    let (width, _) = list.canvas_size();
    if view.party.len() > 2 {
        party_compact(list, view, width);
        return;
    }"""),
("""/// One row of a member's gauges: where it starts, how wide the column is, its label and its fill.
struct GaugeRow {""",
"""/// More than two members: small corner pictures, up to six down each side, the gauges beside each picture.
fn party_compact(list: &mut DrawList, view: &MenuView, width: f32) {
    const SIDE: f32 = 56.0;
    const ROW: f32 = 64.0;
    const GAUGE: f32 = 104.0;
    const GAP: f32 = 8.0;
    for (index, member) in view.party.iter().take(12).enumerate() {
        let right = index % 2 == 1;
        let row = f32::from(u8::try_from(index / 2).unwrap_or(5));
        let y = CORNER_TOP + row * ROW;
        let x = if right { width - CORNER_INSET - SIDE - GAP - GAUGE } else { CORNER_INSET };
        let frame = Rect::new(x, y, SIDE, SIDE);
        list.push(Op::Portrait { rect: frame, picture: member.face.map(Picture::Face) });
        let gx = x + SIDE + GAP;
        gauge_row(
            list,
            GaugeRow { x: gx, y: y + 14.0, width: GAUGE, label: "HP", fill: palette::HP },
            (member.hp, member.max_hp),
        );
        gauge_row(
            list,
            GaugeRow { x: gx, y: y + 38.0, width: GAUGE, label: "KI", fill: palette::KI },
            (member.ki, member.max_ki),
        );
    }
}

/// One row of a member's gauges: where it starts, how wide the column is, its label and its fill.
struct GaugeRow {"""),
])

# ---- 第七輪（Z59 移植）：魔改版把新單位的指令清單放在 02:FFC4 等原清單區之外；catalogue 改為照讀，不視為錯誤 ----
edit("crates/ssd-catalogue/src/enemies.rs", [
("""        if start < d::UNIT_COMMAND_LISTS || start >= lists_end {
            return Err(malformed(format!(
                "unit {id}: its command list at ${start:06X} is outside the lists"
            )));
        }
        // A list ends where the next one in the ROM begins (the pointers ascend with the ids,
        // but ask all of them, not only the next id's).
        let end =
            command_pointers.iter().copied().filter(|&p| p > start).min().unwrap_or(lists_end);""",
"""        let outside = start < d::UNIT_COMMAND_LISTS || start >= lists_end;
        // A list ends where the next one in the ROM begins (the pointers ascend with the ids,
        // but ask all of them, not only the next id's). A list the mod moved outside the original
        // area is read up to the next list there, at most 64 bytes, never across its bank.
        let end = if outside {
            let bank_end = (start | 0xFFFF) + 1;
            command_pointers.iter().copied().filter(|&p| p > start).min().unwrap_or(bank_end).min(start + 64).min(bank_end)
        } else {
            command_pointers.iter().copied().filter(|&p| p > start).min().unwrap_or(lists_end)
        };"""),
])

# ---- 第八輪補充（T60）：清單取用 22:C150→22:EC80 把單位 31（基紐）改指 02:BB99（最後一格空白，身體交換由重組程式補上）；
# catalogue 照 ROM 改讀，HD 能力頁才不會出現兩次身體交換（02:FFEA 那份最後一格是 2E，只給敵方用）。----
edit("crates/ssd-catalogue/src/enemies.rs", [
("""        enemies.push(Enemy {""",
"""        // T60: the list fetch (22:C150, then 22:EC80) hands unit $31 another list (CPX #$0062; BNE; LDA #list; RTL).
        let (start, end) = match rom.slice(0x22_EC80, 9) {
            Ok(code) if id == 0x31 && code[..6] == [0xE0, 0x62, 0x00, 0xD0, 0x04, 0xA9] && code[8] == 0x6B => {
                let at = 0x02_0000 | u32::from(code[6]) | u32::from(code[7]) << 8;
                let next = command_pointers.iter().copied().filter(|&p| p > at).min().unwrap_or(lists_end);
                (at, next.min(at + 64).min((at | 0xFFFF) + 1))
            }
            _ => (start, end),
        };
        enemies.push(Enemy {"""),
])

# （第三輪「native_palette」已移除：改用 ROM 自己的 09:D300 / 09:E300 調色盤，見上方 art.rs 修改）
# ---- 第四輪：存檔格式改為本改版 ROM 的新版面（12 人隊伍使存檔變大），否則讀檔後道具袋綁不上 ----
# 本版 ROM：標頭 SRAM 32KB；存檔欄位起點 $0100/$0700/$0D00，每欄 $5D0（影像 $4D0 + 頁 $100），備份在 +$1400，
# 存檔標記在影像 +$4C0；道具狀態字 item_extra 由 7E:2BA0 搬到 7E:2C80（見 patchA2 的 7E 位址重新對映）。
edit("crates/ssd-save/src/lib.rs", [
("pub const SRAM_SIZE: usize = 0x2000;", "pub const SRAM_SIZE: usize = 0x8000;"),
("pub const SLOT_BASES: [usize; SLOT_COUNT] = [0x100, 0x600, 0xB00];", "pub const SLOT_BASES: [usize; SLOT_COUNT] = [0x100, 0x700, 0xD00];"),
("pub const SLOT_LEN: usize = 0x4F0;", "pub const SLOT_LEN: usize = 0x5D0;"),
("pub const BACKUP_OFFSET: usize = 0x1000;", "pub const BACKUP_OFFSET: usize = 0x1400;"),
("pub const IMAGE_LEN: usize = 0x3F0;", "pub const IMAGE_LEN: usize = 0x4D0;"),
("pub const MARK_OFFSET: usize = 0x3E0;", "pub const MARK_OFFSET: usize = 0x4C0;"),
("        if bytes.len() == SRAM_SIZE {", "        if bytes.len() >= SLOT_BASES[SLOT_COUNT - 1] + BACKUP_OFFSET + SLOT_LEN {"),
])
edit("re/symbols.toml", [("address = 0x7E2BA0", "address = 0x7E2C80")])

# ---- 第五輪（測試分支：恢復標題畫面存檔編輯器，不套用）----

# ---- 第六輪：存檔選擇畫面不顯示「作弊（CHEATS）」標記 ----
edit("crates/ssd-game/src/menu/driver.rs", [
("                *mark = self.cheat_sidecar.marked(slot, checksum);",
 "                *mark = false && self.cheat_sidecar.marked(slot, checksum);"),
])

# ---- 第八輪（T60）：HD 能力頁必殺技照 T60 在 7E:F900 重組的清單（02:FA00 閘門、02:FA24 重組、bank 11 規則）----
# 基紐（idx 0E）追加 2F 極限爆發、2E 身體交換；悟空（39/3A/3B/3C）、達爾（50）等追加 36 超賽變身；
# （2026-12-14：ROM 11:BF54 原把 0C 飲茶誤列，canonical P84 已改掉，這裡同步移除 0x0C。）
# 悟空 3B（及超賽中的 3C）依 7F:9ACA／7E:0A36 改用 39（02:FFC4）或 3A（02:BC56）的清單（22:D880）。只影響顯示。
edit("crates/ssd-menus/src/view.rs", [
("    pub techniques: Vec<Vec<u8>>,\n",
 "    pub techniques: Vec<Vec<u8>>,\n"
 "    /// T60: one entry per unit id, its whole command list (the slot count, then the command ids).\n"
 "    pub lists: Vec<Vec<u8>>,\n"),
])
edit("crates/ssd-catalogue/src/menus.rs", [
("    StatusLabels { commands, techniques, levels, level_cap: None }",
 "    let lists = catalogue.enemies.iter().map(|unit| unit.commands.clone()).collect();\n"
 "    StatusLabels { commands, techniques, lists, levels, level_cap: None }"),
("                techniques: vec![vec![1, 2]],\n",
 "                techniques: vec![vec![1, 2]],\n                lists: Vec::new(),\n"),
])
edit("crates/ssd-game/src/menu/status.rs", [
("            status: StatusLabels { commands, techniques, levels, level_cap: None },",
 "            status: StatusLabels { commands, techniques, lists: Vec::new(), levels, level_cap: None },"),
("""        let techniques = tables
            .techniques
            .get(usize::from(unit))
            .map(|ids| {""",
"""        let t60 = self.t60_list(unit, record);
        let techniques = t60
            .as_deref()
            .map(t60_techniques)
            .or_else(|| tables.techniques.get(usize::from(unit)).cloned())
            .as_ref()
            .map(|ids| {"""),
("""    /// The members Status lists.""",
"""    /// T60: the command list the game builds at 7E:F900 for the member whose record is at `record` (unit `unit`), when it
    /// builds one (the gate at 02:FA00: Ginyu's record, or a unit of the set 11:B300 tests); `None` for the others, whose
    /// list is the unit's own.
    fn t60_list(&self, unit: u8, record: u32) -> Option<Vec<u8>> {
        let lists = &self.labels.status.lists;
        if lists.is_empty() {
            return None;
        }
        let at = |address: u32| self.byte(address).unwrap_or(0);
        let ssj = at(0x7E_FAE6) == 0xA5;
        let in_set = |u: u8| match u {
            0x3C => ssj,
            0x00 | 0x0F | 0x11 | 0x39 | 0x3A | 0x3B | 0x50 => true,
            _ => false,
        };
        let index = self.byte(record + RECORD_CHARACTER)?;
        // 7E:F821 is compared with the low byte of the record's offset (11:95CB, eight bits).
        let offset = (record.checked_sub(0x7E_0B00)? & 0xFF) as u8;
        // 22:B8F0: a list of one slot, on Ginyu's record, is Ginyu's.
        let own = |u: u8| -> Option<Vec<u8>> {
            let list = lists.get(usize::from(u))?.clone();
            if list.first() == Some(&1) && index == 0x0E && u != 0x31 {
                return lists.get(0x31).cloned();
            }
            Some(list)
        };
        if index != 0x0E && !in_set(unit) {
            return None;
        }
        // 11:8400: Ginyu's body taken (7E:F820 = A5 in battle, $15F1 = 2): the unit of 7E:F8E8.
        let mut unit = unit;
        if (unit == 0x31 || unit >= 0x60) && at(0x7E_F820) == 0xA5 && at(0x7E_15F1) == 2 {
            let other = at(0x7E_F8E8);
            if other != 0 && other != 0x31 {
                unit = other;
            }
        }
        // 22:D880: Goku's forms read Goku's lists.
        let source = if unit == 0x3B || (unit == 0x3C && ssj) {
            let gold = at(0x7F_9ACA) != 0xA5 && at(0x7E_0A36) & 0x80 != 0;
            if gold { 0x3A } else { 0x39 }
        } else {
            unit
        };
        let list = own(source)?;
        let count = *list.first()?;
        // 11:9593: Ginyu's two extra slots, or the others' one.
        // 7E:FAEC-FAED is the record's offset, stored by the builder itself (25:9588, TYA; STA, sixteen bits): its high
        // byte is 0 but for the ninth record. The HD page does not run the builder, so the byte is computed, not read.
        let high = (record.checked_sub(0x7E_0B00)? >> 8) & 0xFF;
        let swapped = high == 0 && at(0x7E_F820) == 0xA5 && at(0x7E_F821) == offset;
        let ginyu = high == 0 && !in_set(unit) && (unit == 0x31 || swapped);
        // fix_ginyu_goku_1216 (22:9830, FAEF = A6): our Ginyu in a body of the set (Goku 39) keeps the body's list and
        // gets Super Saiyan (36), then Ginyu's Limit Burst (2F) and Body Change (2E).
        let ginyu3 = swapped && in_set(unit);
        // 11:95E3: fewer than 3 slots (Ginyu) or 5 (the others) make 5.
        let total = if ginyu3 {
            if count < 3 { 5 } else { count + 3 }
        } else if ginyu {
            if count < 3 { 5 } else { count + 2 }
        } else if count < 5 {
            5
        } else {
            count + 1
        };
        let mut out = vec![total];
        for slot in 1..=total {
            let at_slot = if slot == total { 0 } else { slot };
            let id = if at_slot == 0 {
                if ginyu3 { 0x2E } else if in_set(unit) { 0x36 } else { 0x2E }
            } else if (ginyu || ginyu3) && at_slot + 1 == total {
                if ginyu3 { 0x2F } else if in_set(unit) { 0x36 } else { 0x2F }
            } else if ginyu3 && at_slot + 2 == total {
                0x36
            } else if count >= at_slot {
                list.get(usize::from(at_slot)).copied().unwrap_or(0xFF)
            } else {
                0xFF
            };
            out.push(id);
        }
        Some(out)
    }

    /// The members Status lists."""),
("""/// The steps of Back from the HD Status screen""",
"""/// The command ids of a whole list the Status page draws: after the plain attack, without the blank lines.
fn t60_techniques(list: &[u8]) -> Vec<u8> {
    let Some((&count, rest)) = list.split_first() else { return Vec::new() };
    rest.iter().take(usize::from(count)).skip(1).copied().filter(|&id| id != 0xFF).collect()
}

/// The steps of Back from the HD Status screen"""),
])

# ---- 第九輪（T60）：條紋淡入的片段也可由「鏡像」的完整姿勢美術承接 ----
# 原版弗力札只當敵人（美術朝左）；T60 讓他當隊友（朝右）。一般姿勢已會鏡像比對，但條紋淡入（速度線現身）的
# 片段由 partial::containing 找「包住它的完整姿勢」時不試鏡像 → 找到別的角色（黃色球根人等）的美術，前腳出現色塊。
# 新增 containing_either：先照原樣、再試鏡像（同一調色盤群組內取最小的輪廓），holding() 依此回傳鏡像旗標，
# 放置時對美術加上 MIRROR（與 Exact 鏡像相同的繪製路徑）。原 containing 保留不動（測試照舊）。
edit("crates/ssd-hd/src/art/partial.rs", [
("""/// Whether art made for `palette` that holds `pose` (see [`containing`]) can draw it in the colours""",
"""/// [`containing`], also trying each object mirrored left to right (the fourth answer: the object holds the pose
/// mirrored, its art is to be drawn mirrored). A fighter whose art the pack has only facing the other way (Frieza as a
/// party member, T60) fades in in stripes that only the mirrored art holds.
pub(crate) fn containing_either(
    index: &ArtIndex,
    row: &[[u8; 3]; 16],
    pose: &Pose,
) -> Option<(u32, i32, i32, bool)> {
    let usable = |at: &u32| index.objects()[*at as usize].field() == pose.field;
    let points: Vec<(usize, usize)> = (0..pose.h)
        .flat_map(|y| (0..pose.w).map(move |x| (x, y)))
        .filter(|&(x, y)| pose.arr[y * pose.w + x] != 0)
        .collect();
    let opaque = points.len() as u32;
    let mut used = 0_u16;
    for &(x, y) in &points {
        used |= 1 << (pose.arr[y * pose.w + x] & 15);
    }
    let mut groups: Vec<(bool, std::cmp::Reverse<u32>, u32, &PaletteGroup)> = index
        .palette_groups()
        .iter()
        .filter(|group| group.palette.mask != 0 && group.objects.iter().any(usable))
        .map(|group| {
            let distance = group.palette.distance(row);
            let matching = matching(&group.palette, row, used);
            (distance > MAX_PALETTE_DISTANCE, std::cmp::Reverse(matching), distance, group)
        })
        .collect();
    groups.sort_by_key(|&(far, matching, distance, _)| (far, matching, distance));
    let mut start = 0;
    while start < groups.len() {
        let par = (groups[start].0, groups[start].1);
        let end = start + groups[start..].iter().take_while(|g| (g.0, g.1) == par).count();
        // (the smallest object of the run that holds the pose as it faces, as `containing` picks; only when none does, the
        // smallest that holds it mirrored. 2026-12-16: one pass over both let a smaller object that holds a piece only
        // mirrored win over the art the piece is of, so a close-up drew mirrored every other frame, Recoome's Eraser Gun)
        for mirrored in [false, true] {
            let mut best: Option<(u32, u32, i32, i32)> = None;
            for &(.., group) in &groups[start..end] {
                for &at in group.objects.iter().filter(|at| usable(at)) {
                    let object = &index.objects()[at as usize];
                    let (w, h) = (usize::from(object.width), usize::from(object.height));
                    let size = object.opaque();
                    if size < opaque || w < pose.w || h < pose.h || best.is_some_and(|b| size >= b.0) {
                        continue;
                    }
                    'places: for dy in 0..=h - pose.h {
                        for dx in 0..=w - pose.w {
                            if points.iter().all(|&(x, y)| {
                                let ox = if mirrored { w - 1 - (x + dx) } else { x + dx };
                                object.opaque_at(ox, y + dy)
                            }) {
                                best = Some((size, at, dx as i32, dy as i32));
                                break 'places;
                            }
                        }
                    }
                }
            }
            if let Some((_, at, dx, dy)) = best {
                return Some((at, dx, dy, mirrored));
            }
        }
        start = end;
    }
    None
}

/// Whether art made for `palette` that holds `pose` (see [`containing`]) can draw it in the colours"""),
])
edit("crates/ssd-hd/src/art.rs", [
("    partials: FxHashMap<u64, Option<(u32, i32, i32)>>,",
 "    partials: FxHashMap<u64, Option<(u32, i32, i32, bool)>>,"),
("    fn holding(&mut self, pose: &Pose, row: &[[u8; 3]; 16]) -> Option<(Pose, u32)> {",
 "    fn holding(&mut self, pose: &Pose, row: &[[u8; 3]; 16]) -> Option<(Pose, u32, bool)> {"),
("                let found = partial::containing(&self.pack.art, row, pose);",
 "                let found = partial::containing_either(&self.pack.art, row, pose);"),
("        let (at, dx, dy) = found?;\n        let object = &self.pack.art.objects()[at as usize];",
 "        let (at, dx, dy, mirrored) = found?;\n        let object = &self.pack.art.objects()[at as usize];"),
("        let arr = (0..h * w).map(|n| u8::from(object.opaque_at(n % w, n / w))).collect();\n"
 "        Some((Pose { arr, w, h, org: (pose.org.0 - dx, pose.org.1 - dy), ..pose.clone() }, at))",
 "        let arr = (0..h * w)\n"
 "            .map(|n| u8::from(object.opaque_at(if mirrored { w - 1 - n % w } else { n % w }, n / w)))\n"
 "            .collect();\n"
 "        Some((Pose { arr, w, h, org: (pose.org.0 - dx, pose.org.1 - dy), ..pose.clone() }, at, mirrored))"),
("            let (found_pose, at, shaped) = match self.shaped(pose) {\n"
 "                Some(at) => (pose.clone(), at, true),",
 "            let (found_pose, at, shaped, held_mirror) = match self.shaped(pose) {\n"
 "                Some(at) => (pose.clone(), at, true, false),"),
("                        Some((held, at)) => (held, at, false),",
 "                        Some((held, at, mirrored)) => (held, at, false, mirrored),"),
("            placed[n] = Some((self.placed(&found_pose, at, &rows[n], shaped), at));\n"
 "            sources[n] = if shaped { ArtSource::Shaped } else { ArtSource::Held };",
 "            let placed_at = if held_mirror { at | MIRROR } else { at };\n"
 "            placed[n] = Some((self.placed(&found_pose, at, &rows[n], shaped), placed_at));\n"
 "            sources[n] = if shaped { ArtSource::Shaped } else { ArtSource::Held };"),
])

# ---- 第十輪（T60）：顯示中載入 VRAM 的幀，只要沒動到該背景圖層自己的圖磚表與圖磚，HD 背景照畫 ----
# 戰鬥待機（Pick/Auto）時上方頭像眨眼，每 24 幀在顯示中上傳頭像圖磚；原本 Classes::find 只要該幀有任何 VRAM 寫入
# 就整幀不畫 HD 背景 → 戰場背景每 24 幀退回原始低解析 2 幀（閃屏）。改成逐圖層檢查：寫入落在該圖層的圖磚表或它
# 用到的圖磚才略過該圖層。圖層鍵值仍用幀開始時的 VRAM（寫入沒碰到它，內容不變）。
edit("crates/ssd-hd/src/bgart.rs", [
("""        let mut slots = Vec::new();
        // A frame that loads VRAM while it is displayed is not a picture of one layer
        if !log.vram_writes.is_empty() {
            return slots;
        }
        for (class, keys, _) in &self.by_class {""",
"""        let mut slots = Vec::new();
        for (class, keys, _) in &self.by_class {"""),
("""            let regs = &shown.regs;
            let large = regs.bg_large_tiles[bg];
            let planes = if class.mode == 0 || bg >= 2 { 2 } else { 4 };
            let key = layer_key(""",
"""            let regs = &shown.regs;
            let large = regs.bg_large_tiles[bg];
            let planes = if class.mode == 0 || bg >= 2 { 2 } else { 4 };
            // A frame that loads this layer's map or tiles while it is displayed is not a picture of it
            // (writes elsewhere, a portrait's tiles, leave the layer as the frame began)
            if !log.vram_writes.is_empty()
                && layer_touched(&log.vram, &log.vram_writes, class, large, planes)
            {
                continue;
            }
            let key = layer_key("""),
("""/// `BgPix::colour` of a pixel whose layer draws nothing there (the art's own colour stands).""",
"""/// Whether one of `writes` lands in the tile map of the layer of `class` or in the character data of a
/// tile its keyed rows use (in `vram` as the frame began), the words [`layer_key`] reads.
fn layer_touched(
    vram: &[u16],
    writes: &[ssd_oracle::VramWrite],
    class: &Class,
    large: bool,
    planes: usize,
) -> bool {
    let screens = match class.size {
        0 => 1,
        1 | 2 => 2,
        _ => 4,
    };
    let map = usize::from(class.map_base);
    let map_end = map + screens * 1024;
    let (width, _) = layer_size(class.size, large);
    let columns = width / if large { 16 } else { 8 };
    let words = planes * 4;
    let mut chars: Vec<(usize, usize)> = Vec::new();
    let mut used = std::collections::BTreeSet::new();
    for ty in usize::from(class.rows[0])..usize::from(class.rows[1]) {
        for tx in 0..columns {
            used.insert(map_word(vram, class.map_base, class.size, tx, ty) & 0x3FF);
        }
    }
    for tile in used {
        let pieces: &[usize] = if large { &[0, 1, 16, 17] } else { &[0] };
        for piece in pieces {
            let at = (usize::from(class.char_base) + (usize::from(tile) + piece) * words) & 0x7FFF;
            chars.push((at, at + words));
        }
    }
    writes.iter().any(|write| {
        let a = usize::from(write.address) & 0x7FFF;
        (map..map_end).contains(&(a)) || (map_end > 0x8000 && a < map_end - 0x8000)
            || chars.iter().any(|&(s, e)| a >= s && a < e)
    })
}

/// `BgPix::colour` of a pixel whose layer draws nothing there (the art's own colour stands)."""),
])

# ---- 第十一輪（T60）：一格只有最上面幾條線是強制黑屏時，HD 畫面照第一條顯示線畫（不畫黑線）----
# 魔改的 VRAM 佇列預算不足時借顯示期 4 線並關畫面上傳（22:B012）；Rush（jgenesis）時序下會延到第 1～2 條線，
# 戰鬥待機每 8 格游標閃爍時頂端閃黑線（snes9x 只借到不顯示的第 0 線，看不到）。ROM 端改成分格延後會讓背景
# 與選單分幾格才畫完，不採用；改在幀記錄完成時，把開頭 ≤4 條線的強制黑屏改用第一條顯示線的暫存器。
# 只影響 HD 畫面的來源（幀記錄），Classic 畫面照 PPU 原樣。
edit("third_party/jgenesis/backend/snes-core/src/ppu/linelog.rs", [
("""        log.v_hi_res = v_hi_res;
        log.complete = true;
        self.recording = false;
    }""",
"""        log.v_hi_res = v_hi_res;
        // A frame whose display is turned on a few lines late (a VRAM upload of the game finished with the screen
        // off past the end of vblank): those lines take the registers of the first line shown, so the HD picture
        // has no black line at its top edge.
        if log.entries.first().is_some_and(|entry| entry.regs.forced_blanking) {
            if let Some(shown) = log.entries.iter().position(|entry| !entry.regs.forced_blanking) {
                let first = log.entries[shown];
                if first.scanline <= 5 {
                    for entry in &mut log.entries[..shown] {
                        entry.regs = first.regs;
                    }
                }
            }
        }
        log.complete = true;
        self.recording = false;
    }"""),
])

# ---- 第七輪（T60）：譯名改用 RetroArch 核心 c12z、補魔改新增台詞（見 t60_text.py）----
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import t60_text
for rel, fn in (("translations/zh-tw/zh-tw.tsv", t60_text.zh), ("translations/zh-tw/ui-zh-tw.tsv", t60_text.ui),
                ("translations/zh-hk/zh-hk.tsv", t60_text.hk)):
    q = root / rel
    q.write_text(fn(q.read_text(encoding="utf-8")), encoding="utf-8", newline="")


# ---- 第十二輪（T60）：作弊區由 7F:FF00 搬到 7F:F200 ----
# T60 把 7F:FE00-FF9F 當工作記憶體（RetroArch 核心實測：修行戰開打即寫入 FF00-FF1F），作弊區的標記被蓋掉，
# Rush 便視作弊為全關（Z 卡、卡片用不完、傷害、防禦、經驗、金錢、遇敵全部失效）。7F:F200-F2FF 在原版與
# T63 的程式碼中都沒有長位址引用，實跑（標題、地圖、修行場、整場修行戰）也從未寫入。
# 2026-12-13 改到 7F:F260：T60 的防閃爍精靈程式用 MVN（25:897D、25:8989，不是長位址指令）把 OAM 備份到
# 7F:F000-F21F，高位表 32 位元組蓋掉 7F:F200-F21F；基紐特戰隊那場打到一半起 Z 卡就不再發。F220-F2EF 無任何存取。
edit("crates/ssd-game/src/cheats.rs", [
("pub const BLOCK: u32 = 0x7F_FF00;", "pub const BLOCK: u32 = 0x7F_F260;"),
('assert_eq!(BLOCK + BLOCK_LEN as u32 - 1, 0x7F_FF1F, "the block ends at $7F:FF1F");',
 'assert_eq!(BLOCK + BLOCK_LEN as u32 - 1, 0x7F_F27F, "the block ends at $7F:F27F");'),
])

# ---- 第十三輪（T60）：資料包（自由成長等）可套用在 2 MiB 的 T60 ROM ----
# 上游只收 1 MiB 的原版 ROM，且把資料包的目錄與資料放在 $20:8000 起；T60（P69）是 2 MiB，$20-$26 與 $3F
# 都有魔改內容，$27-$3E 全空。放寬大小檢查，並把資料包的區段移到 $28 起、2 MiB 時用到 $3E 為止。
edit("crates/ssd-mod/src/image.rs", [
("const FIRST_BANK: u8 = 0x20;", "const FIRST_BANK: u8 = 0x28;"),
("const LAST_BANK_2_MIB: u8 = 0x3F;", "const LAST_BANK_2_MIB: u8 = 0x3E;"),
("pub(crate) const DIRECTORY_BUS: u32 = 0x20_8000;", "pub(crate) const DIRECTORY_BUS: u32 = 0x28_8000;"),
("""    if rom.len() != ROM_LEN {
        return Err(PackError::RomSize { len: rom.len() });""",
"""    if rom.len() != ROM_LEN && rom.len() != 2 * ROM_LEN {
        return Err(PackError::RomSize { len: rom.len() });"""),
])
edit("crates/ssd-mod/src/check.rs", [
("""    if rom.len() != ROM_LEN {
        errors.push(PackError::RomSize { len: rom.len() });""",
"""    if rom.len() != ROM_LEN && rom.len() != 2 * ROM_LEN {
        errors.push(PackError::RomSize { len: rom.len() });"""),
])

# 重播：映像檔前 1 MiB 不等於 2 MiB 的 T60 ROM；整份映像檔的 CRC 相符即可（它已包含 ROM）。
edit("crates/ssd-oracle/src/replay.rs", [
("""        let rom_crc32 = ssd_rom::crc32(rom);
        if rom_crc32 != self.rom_crc32 {""",
"""        let rom_crc32 = ssd_rom::crc32(rom);
        if rom_crc32 != self.rom_crc32 && ssd_rom::crc32(&image) != tag.image_crc32 {"""),
])

# ---- 第十四輪（T60）：自由成長的等級上限也套用在弗力札（13）與基紐（14）----
# 上游只讓有等級表的 0-7 號突破原上限；T60 的兩人成長表在 $23:8400/$23:8700，上限表在 03:FE30。
# - 等級表／上限：13、14 讀 T60 的位置；升級、提升、波倫加等掛點都把兩人當成有等級表的角色。
# - 寬等級與 EXP 高位元組（狀態區只有 12 格）：兩人借用 8、9 號（沒有等級的角色，從不寫入）那兩格，
#   存檔附檔格式不變；BP 快照高位放在區塊 +3A/+3C（未用、不存檔，快照只在戰鬥前後用）。
# - T60 的「BP 還原」（23:8C00，戰鬥結束時）把 BP 設成累計表[min(等級,48)]：超過 48 級時改用延伸曲線的
#   累計值（同時寫隊員記錄、快照與名冊），HP／KI 上限同理。
STATE = "crates/ssd-game/src/mods/state.rs"
LEVELS = "crates/ssd-game/src/mods/levels.rs"

def edit_all(rel, old, new, count):
    p = root / rel
    s = p.read_text(encoding="utf-8")
    if s.count(old) != count:
        sys.exit(f"[patch 失敗] {rel} 預期 {count} 處：\n{old[:80]}（實際 {s.count(old)}）")
    p.write_text(s.replace(old, new), encoding="utf-8", newline="")

edit(STATE, [
("""pub fn wide_level_at(id: u8) -> u32 {
    LEVELS_AT + 2 * u32::from(id)
}
#[must_use]
pub fn exp_high_at(id: u8) -> u32 {
    LEVELS_AT + 2 * u32::from(CHARACTERS) + u32::from(id)
}""",
"""pub fn wide_level_at(id: u8) -> u32 {
    LEVELS_AT + 2 * u32::from(level_slot(id).unwrap_or(id))
}
#[must_use]
pub fn exp_high_at(id: u8) -> u32 {
    LEVELS_AT + 2 * u32::from(CHARACTERS) + u32::from(level_slot(id).unwrap_or(id))
}

/// T60: Frieza (13) and Ginyu (14) level past their cap too. The state keeps twelve wide levels; the two take the slots of
/// characters 8 and 9, who have no level table (nothing writes theirs), so the sidecar keeps its layout.
#[must_use]
pub fn level_slot(id: u8) -> Option<u8> {
    match id {
        13 => Some(8),
        14 => Some(9),
        8 | 9 => None,
        id if id < CHARACTERS => Some(id),
        _ => None,
    }
}

/// Whether character `id` has a wide level and an EXP high byte in the state.
#[must_use]
pub fn has_level_slot(id: u8) -> bool {
    level_slot(id).is_some()
}"""),
("    (id < CHARACTERS).then_some(SNAPSHOT_HIGH + 2 * usize::from(id))",
 """    // T60: id 9 (no such character in T60) lends its two bytes to party slot 9 (`record_high`); Frieza (13) and Ginyu (14)
    // keep theirs at +0x3E and +0x3C, after the completed game's marker (+0x38..+0x3B), which they used to overlap.
    match id {
        9 => None,
        13 => Some(SNAPSHOT_HIGH + 0x1E),
        14 => Some(SNAPSHOT_HIGH + 0x1C),
        id if id < CHARACTERS => Some(SNAPSHOT_HIGH + 2 * usize::from(id)),
        _ => None,
    }"""),
("""    if id < CHARACTERS && levels_live(wram) {
        let at = at(wide_level_at(id));""",
 """    if has_level_slot(id) && levels_live(wram) {
        let at = at(wide_level_at(id));"""),
("    if id < CHARACTERS && levels_live(wram) { wram[at(exp_high_at(id))] } else { 0 }",
 "    if has_level_slot(id) && levels_live(wram) { wram[at(exp_high_at(id))] } else { 0 }"),
])

edit(LEVELS, [
("""use super::state::{
    BLOCK, CHARACTERS, LEVELS_MARK,""",
 """use super::state::{
    BLOCK, LEVELS_MARK,"""),
("""    SCRATCH_END, exp_high_at, level_agreeing, party_record, snapshot_at, snapshot_high,
    wide_level_at,
};""",
 """    SCRATCH_END, exp_high_at, has_level_slot, level_agreeing, party_record, snapshot_at,
    snapshot_high, wide_level_at,
};"""),
("""    let pointer = ctx.peek16(LEVEL_POINTERS + 2 * u32::from(id));
    let at = 0x02_0000 | u32::from(pointer);""",
 """    let at = match id {
        T60_FRIEZA => T60_FRIEZA_ROWS,
        T60_GINYU => T60_GINYU_ROWS,
        _ => 0x02_0000 | u32::from(ctx.peek16(LEVEL_POINTERS + 2 * u32::from(id))),
    };"""),
("/// One row of a character's table at a level:",
 """/// T60: Frieza and Ginyu have level tables of 48 rows in bank 23, and caps in T60's own cap table.
const T60_FRIEZA: u8 = 13;
const T60_GINYU: u8 = 14;
const T60_FRIEZA_ROWS: u32 = 0x23_8400;
const T60_GINYU_ROWS: u32 = 0x23_8700;
const T60_CAPS: u32 = 0x03_FE30;
/// `23:8C8C`: the end of T60's BP restore (`23:8C00`, run once at the end of a fight), which sets the BP of Frieza (units
/// `$35` to `$38`) and Ginyu (unit `$31`) to its table of totals at `min(level, 48)`, in the record, the snapshot and the roster.
const T60_BP_RESTORE_END: u32 = 0x23_8C8C;

/// Whether character `id` has a level table: Goku to Vegeta, and T60's Frieza and Ginyu.
fn has_table(id: u8) -> bool {
    id < WITH_TABLE || id == T60_FRIEZA || id == T60_GINYU
}

/// The game's cap of character `id` (47 or 48), T60's table for Frieza and Ginyu (48 when it does not hold a level).
fn game_cap(ctx: &Ctx<'_>, id: u8) -> u8 {
    if id == T60_FRIEZA || id == T60_GINYU {
        let cap = ctx.peek8(T60_CAPS + u32::from(id));
        return if (1..=48).contains(&cap) { cap } else { 48 };
    }
    ctx.peek8(u32::from(id) + GAME_CAPS)
}

/// `23:8C8C`: with the level cap, a Frieza or Ginyu past the game's cap gets the BP, maximum HP and maximum KI of the extended
/// curve at his level (T60's restore stopped at the row of 48), in the record, the snapshot (and its high part) and the roster;
/// HP and KI above the new maxima come down to them. Then T60's code ends as before.
fn t60_bp_restore(ctx: &mut Ctx<'_>) {
    if level_cap(ctx).is_some() {
        for slot in 0..T60_PARTY_RECORDS {
            let record = party_record(slot);
            if ctx.peek8(record + FLAGS) == 0 {
                continue;
            }
            let id = ctx.peek8(record + CHARACTER);
            let unit = ctx.peek8(record + 1);
            let roster = match id {
                T60_FRIEZA if (0x35..=0x38).contains(&unit) => 0x7E_29A0,
                T60_GINYU if unit == 0x31 => 0x7E_29C0,
                _ => continue,
            };
            let level = effective_level(ctx, record);
            if level <= u16::from(game_cap(ctx, id)) {
                continue;
            }
            let point = anchor(ctx, id).at(level);
            set_bp(ctx, record, point.bp);
            let (low, high) = super::state::split(point.bp);
            write24(ctx, snapshot_at(id), low);
            write24(ctx, roster + BP, low);
            if let Some(high_at) = snapshot_high(id) {
                if high != 0 {
                    make_block_live(ctx);
                }
                if block_live_ctx(ctx) {
                    ctx.write16(BLOCK + high_at as u32, high);
                }
            }
            let max_ki = point.ki.min(HP_KI_MAX) as u16;
            for base in [record, roster] {
                ctx.write16(base + MAX_HP, point.max_hp);
                ctx.write16(base + MAX_KI, max_ki);
                if ctx.peek16(base + HP) > point.max_hp {
                    ctx.write16(base + HP, point.max_hp);
                }
                if ctx.peek16(base + KI) > max_ki {
                    ctx.write16(base + KI, max_ki);
                }
            }
        }
    }
    ctx.resume_at(T60_BP_RESTORE_END);
}

/// `06:E930`: the `PLY` after the map set-up's copy (`06:E8EE`, at every load of a save and at the end of every battle) stored
/// byte `$0E` of the member's level row into the record, the row read at the record's level byte. Past the game's cap that row
/// is not the character's (the table ends at the cap, and a level above 99 reads row 99): with the level cap, a character with a
/// table past his cap gets byte `$0E` of the extended curve at his level, as the level-up gives it.
const TIE_COPY_END: u32 = 0x06_E930;

fn tie_copy(ctx: &mut Ctx<'_>) {
    let offset = u32::from(ctx.x());
    if level_cap(ctx).is_some() && offset < 0x20 * T60_PARTY_RECORDS && offset % 0x20 == 0 {
        let record = party_record(0) + offset;
        let id = ctx.peek8(record + CHARACTER);
        if has_table(id) {
            let level = effective_level(ctx, record);
            if level > u16::from(game_cap(ctx, id)) {
                let row = row_at(ctx, id, level);
                ctx.write8(record + BYTE_0E, row.byte_0e);
            }
        }
    }
    ctx.resume_at(TIE_COPY_END);
}

/// One row of a character's table at a level:"""),
("    (id < WITH_TABLE).then_some((record, id))", "    has_table(id).then_some((record, id))"),
("    if id >= WITH_TABLE {\n        ctx.resume_at(GIFT_KEY);", "    if !has_table(id) {\n        ctx.resume_at(GIFT_KEY);"),
("    id < WITH_TABLE\n        && effective_level(ctx, record) >= u16::from(ctx.peek8(GAME_CAPS + u32::from(id)))",
 "    has_table(id)\n        && effective_level(ctx, record) >= u16::from(game_cap(ctx, id))"),
("        patch(\"mod_fp_porunga_wish\", WISH_KEY, wish_step),",
 "        patch(\"mod_fp_porunga_wish\", WISH_KEY, wish_step),\n        patch(\"mod_fp_t60_bp_restore\", T60_BP_RESTORE_END, t60_bp_restore),\n        patch(\"mod_fp_tie_copy\", TIE_COPY_END, tie_copy),"),
])
edit_all(LEVELS, "ctx.peek8(GAME_CAPS + u32::from(id))", "game_cap(ctx, id)", 2)
edit_all(LEVELS, "id < CHARACTERS", "has_level_slot(id)", 4)

# 存檔選單的摘要：隊長的寬等級依同樣的格位對照讀
edit("crates/ssd-game/src/menu/save.rs", [
("""                .and_then(|levels| levels.get(2 * usize::from(leader)..2 * usize::from(leader) + 2))""",
 """                .and_then(|levels| {
                    let slot = usize::from(crate::mods::state::level_slot(leader)?);
                    levels.get(2 * slot..2 * slot + 2)
                })"""),
])

# ---- 第十六輪（T60）：寬 BP 穿過 T60 自己的 BP 複製；十二格隊伍；界王拳旗標的新位址 ----
# 1. T60 把原版的快照存檔（01:FE4B）與複製到 A 方（05:AE81）換成自己的程式（22:A500、22:BC58），RTL 不是原版的，
#    上游掛在原版 RTL（01:FE7D、05:AE94）的寬 BP 掛點從不執行：BP 超過 16,777,215 的角色在戰鬥中只剩低 24 位元，
#    戰後高位被清掉（悟空 16,777,632 → 416，背景實測）。T60 另有自己的複製（悟飯的十分之一、快照到紀錄、基紐身體交換的
#    快照與紀錄備份）；這些都改由掛點把高位一起帶過去。界王拳的加法也是 T60 的（22:E3E0，上限 9,999,999）。
# 2. 魔改底的隊伍有十二格（0x180），上游只認九格；後期第十人（比克或悟空）落在第 9 格。第 9 格的高位借用沒有這個
#    角色的 id 9 快照高位（+0x32，存檔附檔會存），第 10、11 格不會有人。弗力札的快照高位原在 +0x3A，與破關標記
#    SSDc（+0x38..+0x3B）重疊，改到 +0x3E。
# 3. 魔改底把 $0C20-$0C46 的戰鬥變數搬到 $0A20 起（$0C20 起是第 10-12 格紀錄）：界王拳旗標 $0C36 → $0A36。
STATE_RS = "crates/ssd-game/src/mods/state.rs"
edit(STATE_RS, [
("pub const PARTY_SLOTS: u32 = 9;",
 "/// T60: ten of the twelve party records have a high part (the tenth is the last member of a full party).\npub const PARTY_SLOTS: u32 = 10;\n/// T60: the high part of party slot 9, in the bytes of the snapshot of character 9 (no such character in T60).\npub const SLOT_9_HIGH: usize = SNAPSHOT_HIGH + 2 * 9;"),
("        return Some(PARTY_HIGH + 2 * k as usize);",
 "        return Some(if k == 9 { SLOT_9_HIGH } else { PARTY_HIGH + 2 * k as usize });"),
("""        events.push(HostEvent::Wram { address: MARKER_AT, bytes: MARKER.to_vec() });
    }""",
 """        // T60: the snapshot high parts of Frieza and Ginyu (+0x3C..+0x3F) are not saved; they start at zero too.
        events.push(HostEvent::Wram { address: BLOCK + 0x3C, bytes: vec![0; 4] });
        events.push(HostEvent::Wram { address: MARKER_AT, bytes: MARKER.to_vec() });
    }"""),
])

edit(LEVELS, [
("""    snapshot_high, wide_level_at,
};""",
 """    snapshot_high, wide_level_at,
};
use super::state::record_high;"""),
("MARKER, MARKER_AT, PARTY_HIGH, PARTY_SLOTS,", "MARKER, MARKER_AT, PARTY_SLOTS,"),
("""/// The 40-bit BP of the record.
fn bp_of(ctx: &Ctx<'_>, record: u32) -> u64 {
    let high = if block_live_ctx(ctx) {
        u64::from(ctx.peek16(BLOCK + (PARTY_HIGH as u32 + 2 * slot_of(record))))
    } else {
        0
    };
    u64::from(peek24(ctx, record + BP)) | high << 24
}""",
 """/// The 40-bit BP of the record.
fn bp_of(ctx: &Ctx<'_>, record: u32) -> u64 {
    u64::from(peek24(ctx, record + BP)) | u64::from(record_high_of(ctx, record)) << 24
}"""),
("""fn set_bp(ctx: &mut Ctx<'_>, record: u32, bp: u64) {
    let (low, high) = super::state::split(bp);
    write24(ctx, record + BP, low);
    if high != 0 {
        make_block_live(ctx);
    }
    if block_live_ctx(ctx) {
        ctx.write16(BLOCK + (PARTY_HIGH as u32 + 2 * slot_of(record)), high);
    }
}""",
 """fn set_bp(ctx: &mut Ctx<'_>, record: u32, bp: u64) {
    // A record without a high part (T60's party slots 10 and 11) saturates at 24 bits.
    let bp = if record_high(record).is_some() { bp } else { bp.min(0xFF_FFFF) };
    let (low, high) = super::state::split(bp);
    write24(ctx, record + BP, low);
    set_record_high(ctx, record, high);
}"""),
("""    ctx.resume_at(TIE_COPY_END);
}
""",
 """    ctx.resume_at(TIE_COPY_END);
}

/// T60 has twelve party records (the original nine).
const T60_PARTY_RECORDS: u32 = 12;
/// Side record A, and the word that names the party record a copy to side A is at.
const SIDE_A: u32 = 0x7E_1400;
const PARTY_OFFSET: u32 = 0x7E_14C3;
/// `22:BCC1`: the RTL of T60's copy of the party record at `$14C3` to side A (`05:AE81` jumps to `22:BC58`).
const T60_SIDE_A_COPY_END: u32 = 0x22_BCC1;
/// `22:BB18`: T60's snapshot save loop (`01:FE4B` jumps to `22:A500`, which goes on here), and its end (`JML 22:B974`).
const T60_SNAPSHOT_SAVE: u32 = 0x22_BB18;
const T60_SNAPSHOT_SAVE_END: u32 = 0x22_BBCA;
/// `22:B9A2`: T60's tenth of Gohan's BP (called from `22:B95C` and `22:B98D`, `$06` not zero: units `$10` and `$4D` are kept), and
/// its `RTS`.
const T60_TENTH: u32 = 0x22_B9A2;
const T60_TENTH_END: u32 = 0x22_BA16;
/// `22:BAB1`: the `RTS` of `22:BA80`, which puts the snapshot of the record at `$7E:0B00 + X` back into it and into side A.
const T60_SNAPSHOT_TO_RECORD_END: u32 = 0x22_BAB1;
/// `22:A140`: T60's backup of character `X / 3`'s snapshot to `$7F:9C00 + X` (once: its flag at `$7F:9C80 + X` becomes `$A5`).
const T60_SNAPSHOT_BACKUP: u32 = 0x22_A140;
/// `22:A236`: after T60 put the backed-up snapshots back (`22:A210..A234`), before it puts them into the records.
const T60_SNAPSHOTS_RESTORED: u32 = 0x22_A236;
/// `22:A279`: the last store of T60's copy of a snapshot into the record at `$7E:0B00 + Y` (the copy path only).
const T60_RECORD_FROM_SNAPSHOT: u32 = 0x22_A279;
/// `22:D55B`: after T60's backup of the twelve records to `$7F:9E00`; `22:D572`: its backup of the record at `$7E:0B00 + X`.
const T60_RECORDS_BACKED_UP: u32 = 0x22_D55B;
const T60_RECORD_BACKUP: u32 = 0x22_D572;
/// `22:A319`: the last store of T60's restore of the record at `$7E:0B00 + Y` from its backup (Ginyu's body change undone).
const T60_RECORD_RESTORED: u32 = 0x22_A319;
/// T60's flags of the snapshot backups (`$A5`: backed up).
const T60_BACKUP_FLAGS: u32 = 0x7F_9C80;
const BACKED_UP: u8 = 0xA5;
/// The units whose snapshot T60 keeps a tenth of the BP of (below 16,777,215; none at or above it), and T60's top BP (the ROM's
/// cap, raised from 9,999,999 to the record's 24 bits).
const TENTH_UNITS: [u8; 3] = [0x10, 0x11, 0x4D];
const T60_BP_TOP: u64 = 0xFF_FFFF;
/// The high parts of T60's backups: the block's bytes from `+0x8C`, outside the saved ones and the scratch, with a marker of
/// their own (`SSDt`, as the power-on fill of work RAM is random): ten party slots, then fifteen snapshots.
const T60_AREA_MARKER: u32 = BLOCK + 0x8C;
const T60_AREA_MARK: [u8; 4] = *b"SSDt";
const T60_RECORD_BACKUPS: u32 = BLOCK + 0x90;
const T60_SNAPSHOT_BACKUPS: u32 = BLOCK + 0xA4;
const T60_SNAPSHOT_IDS: u8 = 15;
const T60_AREA_END: u32 = T60_SNAPSHOT_BACKUPS + 2 * T60_SNAPSHOT_IDS as u32;

fn t60_area_live(ctx: &Ctx<'_>) -> bool {
    T60_AREA_MARK.iter().enumerate().all(|(k, &byte)| ctx.peek8(T60_AREA_MARKER + k as u32) == byte)
}

fn make_t60_area_live(ctx: &mut Ctx<'_>) {
    if !t60_area_live(ctx) {
        for at in T60_RECORD_BACKUPS..T60_AREA_END {
            ctx.write8(at, 0);
        }
        for (k, &byte) in T60_AREA_MARK.iter().enumerate() {
            ctx.write8(T60_AREA_MARKER + k as u32, byte);
        }
    }
}

/// The high part of the record at `record` (party, enemy or side), 0 without one or without the block.
fn record_high_of(ctx: &Ctx<'_>, record: u32) -> u16 {
    match record_high(record) {
        Some(offset) if block_live_ctx(ctx) => ctx.peek16(BLOCK + offset as u32),
        _ => 0,
    }
}

/// Sets the high part of the record at `record` (the block made live when it is not zero).
fn set_record_high(ctx: &mut Ctx<'_>, record: u32, high: u16) {
    if let Some(offset) = record_high(record) {
        if high != 0 {
            make_block_live(ctx);
        }
        if block_live_ctx(ctx) {
            ctx.write16(BLOCK + offset as u32, high);
        }
    }
}

fn snapshot_high_of(ctx: &Ctx<'_>, id: u8) -> u16 {
    match snapshot_high(id) {
        Some(offset) if block_live_ctx(ctx) => ctx.peek16(BLOCK + offset as u32),
        _ => 0,
    }
}

fn set_snapshot_high(ctx: &mut Ctx<'_>, id: u8, high: u16) {
    if let Some(offset) = snapshot_high(id) {
        if high != 0 {
            make_block_live(ctx);
        }
        if block_live_ctx(ctx) {
            ctx.write16(BLOCK + offset as u32, high);
        }
    }
}

/// Writes the 40-bit `bp` into character `id`'s snapshot (24 bits for a character without a high part).
fn set_snapshot(ctx: &mut Ctx<'_>, id: u8, bp: u64) {
    let bp = if snapshot_high(id).is_some() { bp } else { bp.min(0xFF_FFFF) };
    let (low, high) = super::state::split(bp);
    write24(ctx, snapshot_at(id), low);
    set_snapshot_high(ctx, id, high);
}

/// The record at `offset` from `$7E:0B00`, when it is one of T60's twelve.
fn t60_record(offset: u32) -> Option<u32> {
    (offset < 0x20 * T60_PARTY_RECORDS && offset % 0x20 == 0).then_some(party_record(0) + offset)
}

/// `22:BCC1`: side A takes the high part of the party record T60 copied into it.
fn t60_side_a_copy(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx)
        && let Some(record) = t60_record(u32::from(ctx.peek16(PARTY_OFFSET)))
    {
        let high = record_high_of(ctx, record);
        set_record_high(ctx, SIDE_A, high);
    }
    ctx.resume_at(T60_SIDE_A_COPY_END);
}

/// `22:BB18`: T60's snapshot save on the 40-bit BP. Each record in use (`$C0` or more) puts its BP into its character's snapshot, a
/// tenth of it for [`TENTH_UNITS`] below [`T60_BP_TOP`] (nothing at or above it), as T60's loop does on 24 bits; then T60's code
/// goes on at the loop's end. Without the block T60's loop runs.
fn t60_snapshot_save(ctx: &mut Ctx<'_>) {
    if !block_live_ctx(ctx) {
        ctx.resume_at(T60_SNAPSHOT_SAVE);
        return;
    }
    for slot in 0..T60_PARTY_RECORDS {
        let record = party_record(slot);
        if ctx.peek8(record + FLAGS) < 0xC0 {
            continue;
        }
        let id = ctx.peek8(record + CHARACTER);
        let bp = bp_of(ctx, record);
        if !TENTH_UNITS.contains(&ctx.peek8(record + 1)) {
            set_snapshot(ctx, id, bp);
        } else if bp < T60_BP_TOP {
            set_snapshot(ctx, id, bp / 10);
        }
    }
    ctx.set_y((0x20 * T60_PARTY_RECORDS) as u16);
    ctx.resume_at(T60_SNAPSHOT_SAVE_END);
}

/// `22:B9A2`: T60's tenth of Gohan's BP on the 40-bit BP. Each record of character 1 with flags bit 7 (and, when `$06` is not
/// zero, a unit other than `$10` and `$4D`) whose BP is 5,000,000 or more and a multiple of ten gets a tenth of it, and so does
/// Gohan's snapshot. Without the block T60's routine runs.
fn t60_tenth(ctx: &mut Ctx<'_>) {
    if !block_live_ctx(ctx) {
        ctx.resume_at(T60_TENTH);
        return;
    }
    let keep_forms = ctx.peek16(0x7E_0006) != 0;
    for slot in 0..T60_PARTY_RECORDS {
        let record = party_record(slot);
        if ctx.peek8(record + CHARACTER) != 1 || ctx.peek8(record + FLAGS) & 0x80 == 0 {
            continue;
        }
        if keep_forms && matches!(ctx.peek8(record + 1), 0x10 | 0x4D) {
            continue;
        }
        let bp = bp_of(ctx, record);
        if bp >= 5_000_000 && bp % 10 == 0 {
            set_bp(ctx, record, bp / 10);
            set_snapshot(ctx, 1, bp / 10);
        }
    }
    ctx.resume_at(T60_TENTH_END);
}

/// `22:BAB1`: the record T60 put its snapshot back into, and side A, take the snapshot's high part.
fn t60_snapshot_to_record(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx)
        && let Some(record) = t60_record(u32::from(ctx.x()))
    {
        let high = snapshot_high_of(ctx, ctx.peek8(record + CHARACTER));
        set_record_high(ctx, record, high);
        set_record_high(ctx, SIDE_A, high);
    }
    ctx.resume_at(T60_SNAPSHOT_TO_RECORD_END);
}

/// `22:A140`: the backup of a snapshot keeps its high part too (only when T60 backs it up: its flag not yet `$A5`).
fn t60_snapshot_backup(ctx: &mut Ctx<'_>) {
    let x = u32::from(ctx.x());
    if x % 3 == 0 && x / 3 < u32::from(T60_SNAPSHOT_IDS) && ctx.peek8(T60_BACKUP_FLAGS + x) != BACKED_UP {
        let id = (x / 3) as u8;
        let high = snapshot_high_of(ctx, id);
        if high != 0 || t60_area_live(ctx) {
            make_t60_area_live(ctx);
            ctx.write16(T60_SNAPSHOT_BACKUPS + 2 * u32::from(id), high);
        }
    }
    ctx.resume_at(T60_SNAPSHOT_BACKUP);
}

/// `22:A236`: the snapshots T60 put back from their backups (flag `$A5`) take back their high parts.
fn t60_snapshots_restored(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx) {
        for id in 0..T60_SNAPSHOT_IDS {
            if ctx.peek8(T60_BACKUP_FLAGS + 3 * u32::from(id)) == BACKED_UP {
                let high = if t60_area_live(ctx) {
                    ctx.peek16(T60_SNAPSHOT_BACKUPS + 2 * u32::from(id))
                } else {
                    0
                };
                set_snapshot_high(ctx, id, high);
            }
        }
    }
    ctx.resume_at(T60_SNAPSHOTS_RESTORED);
}

/// `22:A279`: the record T60 copies its character's snapshot into takes the snapshot's high part.
fn t60_record_from_snapshot(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx)
        && let Some(record) = t60_record(u32::from(ctx.y()))
    {
        let high = snapshot_high_of(ctx, ctx.peek8(record + CHARACTER));
        set_record_high(ctx, record, high);
    }
    ctx.resume_at(T60_RECORD_FROM_SNAPSHOT);
}

/// Keeps the high part of party slot `slot` with T60's backup of its record.
fn back_up_record_high(ctx: &mut Ctx<'_>, slot: u32) {
    if slot < PARTY_SLOTS {
        let high = record_high_of(ctx, party_record(slot));
        if high != 0 || t60_area_live(ctx) {
            make_t60_area_live(ctx);
            ctx.write16(T60_RECORD_BACKUPS + 2 * slot, high);
        }
    }
}

/// `22:D55B`: T60 backed up the twelve records.
fn t60_records_backed_up(ctx: &mut Ctx<'_>) {
    for slot in 0..T60_PARTY_RECORDS {
        back_up_record_high(ctx, slot);
    }
    ctx.resume_at(T60_RECORDS_BACKED_UP);
}

/// `22:D572`: T60 backs up the record at `$7E:0B00 + X`.
fn t60_record_backup(ctx: &mut Ctx<'_>) {
    if let Some(record) = t60_record(u32::from(ctx.x())) {
        back_up_record_high(ctx, slot_of(record));
    }
    ctx.resume_at(T60_RECORD_BACKUP);
}

/// `22:A319`: the record T60 restores from its backup takes back the backup's high part.
fn t60_record_restored(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx)
        && let Some(record) = t60_record(u32::from(ctx.y()))
    {
        let slot = slot_of(record);
        let high = if slot < PARTY_SLOTS && t60_area_live(ctx) {
            ctx.peek16(T60_RECORD_BACKUPS + 2 * slot)
        } else {
            0
        };
        set_record_high(ctx, record, high);
    }
    ctx.resume_at(T60_RECORD_RESTORED);
}

/// A hook that takes the CPU in whatever widths it comes (T60's code is entered in either).
fn patch_any(name: &str, key: u32, func: RoutineFn) -> HookEntry {
    HookEntry { entry_m8: None, entry_x8: None, ..patch(name, key, func) }
}
"""),
("""        patch("mod_fp_tie_copy", TIE_COPY_END, tie_copy),
    ]""",
 """        patch("mod_fp_tie_copy", TIE_COPY_END, tie_copy),
    ]
}

/// T60's copies of the BP that the wide BP goes through (`state`): with the block live, whatever the pack (the block is the packs').
pub(super) fn t60_hooks() -> Vec<HookEntry> {
    vec![
        patch_any("mod_t60_side_a_copy", T60_SIDE_A_COPY_END, t60_side_a_copy),
        patch_any("mod_t60_snapshot_save", T60_SNAPSHOT_SAVE, t60_snapshot_save),
        patch_any("mod_t60_tenth", T60_TENTH, t60_tenth),
        patch_any("mod_t60_snapshot_to_record", T60_SNAPSHOT_TO_RECORD_END, t60_snapshot_to_record),
        patch_any("mod_t60_snapshot_backup", T60_SNAPSHOT_BACKUP, t60_snapshot_backup),
        patch_any("mod_t60_snapshots_restored", T60_SNAPSHOTS_RESTORED, t60_snapshots_restored),
        patch_any("mod_t60_record_from_snapshot", T60_RECORD_FROM_SNAPSHOT, t60_record_from_snapshot),
        patch_any("mod_t60_records_backed_up", T60_RECORDS_BACKED_UP, t60_records_backed_up),
        patch_any("mod_t60_record_backup", T60_RECORD_BACKUP, t60_record_backup),
        patch_any("mod_t60_record_restored", T60_RECORD_RESTORED, t60_record_restored),
    ]"""),
("const KAIOKEN: u32 = 0x7E_0C36;", "const KAIOKEN: u32 = 0x7E_0A36;"),
])

edit("crates/ssd-game/src/mods.rs", [
("""    entries.extend(bp_kaioken::hook_entries());
    // The chapter""",
 """    entries.extend(bp_kaioken::hook_entries());
    entries.extend(levels::t60_hooks());
    // The chapter"""),
])

edit("crates/ssd-game/src/mods/bp_kaioken.rs", [
("""/// `05:9D3D`: the store of the restore's low word""",
 """/// T60: the boost's last add is T60's (`05:ABD8` calls `22:E3E0` and returns at `05:ABDC`), so `05:ABE3` is never reached.
/// `22:E410`, the end of T60's add: the 40-bit sum (T60's own add caps only past the record's 24 bits).
fn t60_boost_end_wrapper(ctx: &mut Ctx<'_>) {
    let multiplier = ctx.read8(MULTIPLIER);
    if multiplier != 0
        && live(ctx)
        && let Some(record) = side_at(ctx.y())
        && let Some(high) = high_at(record)
    {
        let old = wide(read24(ctx, PRE_BOOST_LOW), ctx.read16(PRE_BOOST_HIGH));
        let sum = boosted(old, multiplier);
        let (low, top) = split(sum);
        write24(ctx, record + 0x07, low);
        ctx.write16(high, top);
    }
    ctx.resume_at(T60_BOOST_END_KEY);
}

/// `22:E410`: the end of T60's add of the boost (`SEP #$20`, then `RTL`).
const T60_BOOST_END_KEY: u32 = 0x22_E410;

/// `05:9D3D`: the store of the restore's low word"""),
("""        patch("mod_kaioken_boost_end", BOOST_END_KEY, boost_end_wrapper),""",
 """        patch("mod_kaioken_boost_end", BOOST_END_KEY, boost_end_wrapper),
        patch("mod_t60_kaioken_boost_end", T60_BOOST_END_KEY, t60_boost_end_wrapper),"""),
])

edit("crates/ssd-game/src/mods/features.rs", [
("let kaioken_on = ctx.peek8(0x7E_0C36) & 0x80 != 0;", "let kaioken_on = ctx.peek8(0x7E_0A36) & 0x80 != 0;"),
])
edit("crates/ssd-game/src/mods/party_boosts.rs", [
("const KAIOKEN: u32 = 0x7E_0C36;", "const KAIOKEN: u32 = 0x7E_0A36;"),
])
edit("crates/ssd-game/src/mods/triggers.rs", [
("const PARTY_SLOTS: u32 = 9;", "const PARTY_SLOTS: u32 = 12;"),
])
edit("crates/ssd-hd/src/art.rs", [
("const KAIOKEN_STATE: usize = 0x0C36;", "const KAIOKEN_STATE: usize = 0x0A36;"),
("const PARTY_SLOTS: usize = 9;", "const PARTY_SLOTS: usize = 12;"),
])
edit("crates/ssd-app/src/voice.rs", [
("const RECORDS: usize = 9;", "const RECORDS: usize = 12;"),
])
edit("crates/ssd-game/src/menu.rs", [
("const RECORDS: u32 = 9;", "const RECORDS: u32 = 12;"),
])
edit("crates/ssd-game/src/menu/order.rs", [
("const RECORDS: u32 = 9;", "const RECORDS: u32 = 12;"),
])
edit("crates/ssd-game/src/menu/driver.rs", [
("const PARTY_ROWS: u8 = 9;", "const PARTY_ROWS: u8 = 12;"),
])
# HD 狀態頁：九列，隊伍超過九人時隨游標捲動；人數顯示「n/12」。
edit("crates/ssd-menus/src/screens/status.rs", [
("pub const SLOTS: usize = 9;",
 "pub const SLOTS: usize = 9;\n/// T60: the party records (twelve); a party of more than [`SLOTS`] scrolls with the cursor.\npub const RECORDS: usize = 12;"),
("""    let count = format!("{}/{SLOTS}", view.members.len().min(SLOTS));""",
 """    let count = format!("{}/{RECORDS}", view.members.len().min(RECORDS));
    let first = view.cursor.saturating_sub(SLOTS - 1).min(view.members.len().saturating_sub(SLOTS));"""),
("""    for slot in 0..SLOTS {
        let top = 113.0 + ROW * slot as f32;""",
 """    for row in 0..SLOTS {
        let slot = first + row;
        let top = 113.0 + ROW * row as f32;"""),
])

# ---- 第十七輪（T60）a：重力修行（界王星、太空船重力裝置、比克）不套敵人縮放 ----
# 「倍重力」是敵方單位 0x55-0x5F；自由成長的敵人縮放會依隊伍等級把它的 HP／BP／經驗放大（BP 上萬），
# RetroArch 與原版都是單位表原值。縮放與經驗兩個掛點都跳過這些單位。
SCALING_RS = "crates/ssd-game/src/mods/scaling.rs"
edit(SCALING_RS, [
("""const ROW_LEVEL: u32 = 1;
const ROW_EXP: u32 = 11;""",
 """const ROW_LEVEL: u32 = 1;
const ROW_EXP: u32 = 11;
/// The gravity of the training (units `$55`..=`$5F`, King Kai's planet, the ship's machine, Piccolo's training): not an enemy
/// the party meets, so its numbers stay the unit table's, as in the original.
const GRAVITY: core::ops::RangeInclusive<u8> = 0x55..=0x5F;"""),
("""            if ctx.peek8(base + FLAGS) == 0 || level == 0 {
                continue;
            }""",
 """            if ctx.peek8(base + FLAGS) == 0 || level == 0 || GRAVITY.contains(&ctx.peek8(base + UNIT)) {
                continue;
            }"""),
("""        if row < UNIT_ROWS * UNIT_ROW_LEN && row % UNIT_ROW_LEN == 0 {""",
 """        if row < UNIT_ROWS * UNIT_ROW_LEN
            && row % UNIT_ROW_LEN == 0
            && !GRAVITY.contains(&u8::try_from(row / UNIT_ROW_LEN).unwrap_or(0))
        {"""),
])

# ---- 第十七輪（T60）b：我方弗力札的頭像跟著型態（第一型態 35、第二 36、第三 37、最終 38）----
# 角色 13 的頭像原本固定 0x38（最終型態）。T60 的弗力札紀錄第二位元組就是目前型態的單位（35-38），
# 原版遊戲的角落頭像也是取這個位元組：35/36 共用一組圖（前半／後半），37/38 共用一組（前半／後半）。
edit("crates/ssd-catalogue/src/art.rs", [
("const SECOND_FACE_PICTURES: [u8; 7] = [0x09, 0x0A, 0x0C, 0x50, 0x61, 0x38, 0x31];",
 "const SECOND_FACE_PICTURES: [u8; 8] = [0x09, 0x0A, 0x0C, 0x50, 0x61, 0x36, 0x38, 0x31];"),
("        0x38 => 0x09_D300,\n", "        0x35..=0x38 => 0x09_D300,\n"),
])
edit("crates/ssd-game/src/menu.rs", [
("""    /// The bus address of the party record of a character, if one is in use.
    fn record_of(&self, character: u8) -> Option<u32> {""",
 """    /// The corner face of character `character`: its label's, except T60's Frieza (13), whose face is his form, the unit
    /// byte of his record (`$35` to `$38`), as the original's corner reads it.
    pub(crate) fn face_of(&self, character: u8) -> Option<u8> {
        if character == T60_FRIEZA
            && let Some(unit) = self.record_of(character).and_then(|record| self.byte(record + RECORD_UNIT))
            && (0x35..=0x38).contains(&unit)
        {
            return Some(unit);
        }
        self.labels.characters.get(usize::from(character)).and_then(|label| label.face)
    }

    /// The labels with the faces of the party as they are now ([`MenuProbe::face_of`]).
    #[must_use]
    pub fn form_labels(&self) -> Labels {
        let mut labels = self.labels.clone();
        if let Some(label) = labels.characters.get_mut(usize::from(T60_FRIEZA)) {
            label.face = self.face_of(T60_FRIEZA);
        }
        labels
    }

    /// The bus address of the party record of a character, if one is in use.
    fn record_of(&self, character: u8) -> Option<u32> {"""),
("const RECORD_CHARACTER: u32 = 0x1C;",
 "const RECORD_CHARACTER: u32 = 0x1C;\n/// The unit of a record (its second byte), the corner face of the original.\nconst RECORD_UNIT: u32 = 0x01;\n/// T60's Frieza, character 13.\nconst T60_FRIEZA: u8 = 13;"),
("""            bp: self.bp_of(record)?,
            face: label.and_then(|label| label.face),""",
 """            bp: self.bp_of(record)?,
            face: self.face_of(character),"""),
])
edit("crates/ssd-game/src/menu/cards.rs", [
("                    face: label.and_then(|label| label.face),",
 "                    face: self.face_of(character),"),
])
edit("crates/ssd-game/src/menu/driver.rs", [
("            return Some(screens::order_screen(&order::view(&self.order, labels)));",
 "            return Some(screens::order_screen(&order::view(&self.order, &probe.form_labels())));"),
])

# ---- 第十七輪（T60）c：遊戲速度 0.5～3 倍（選項 → 遊戲玩法，音樂維持原速）----
# 沿用「戰鬥加速」的節拍機制（幾個遊戲幀配幾次畫面更新，聲音晶片時脈取倒數，音樂速度與音高不變），
# 擴充成全程有效的倍數：0.5、1、1.5、2、2.5、3 倍（使用者指定上限 3 倍）。戰鬥中若另開「戰鬥加速」，以戰鬥加速為準。
GP_PAGE = "crates/ssd-menus/src/options/gameplay.rs"
edit(GP_PAGE, [
("pub const BATTLE_SPEED_CHOICES: &[&str] = &[\"Off\", \"1.5x\", \"2.0x\"];",
 """pub const BATTLE_SPEED_CHOICES: &[&str] = &["Off", "1.5x", "2.0x"];

/// The key of the game speed, kept in the slot file: the stored number is the choice's place in [`GAME_SPEED_CHOICES`].
pub const GAME_SPEED: &str = "gameplay.game_speed";
/// The choices of the game speed, the whole game (the field, the menus of the game, the battles) at that many times its
/// speed with the music and the sound effects at theirs; 1.0x is the original.
pub const GAME_SPEED_CHOICES: &[&str] = &["0.5x", "1.0x", "1.5x", "2.0x", "2.5x", "3.0x"];
/// The default game speed: 1.0x.
pub const GAME_SPEED_DEFAULT: u8 = 1;
/// The tempo of each game speed (frames of the game, frames of the screen), in the order of its choices.
pub const GAME_TEMPOS: [(u32, u32); 6] = [(1, 2), (1, 1), (3, 2), (2, 1), (5, 2), (3, 1)];"""),
("""    RowDef {
        key: "gameplay.encounters",""",
 """    RowDef {
        key: GAME_SPEED,
        label: "Game speed (music as is)",
        group: "Game",
        help: "Runs the whole game from 0.5 to 3 times as fast. The music and the sound effects keep their speed and pitch. In a battle, the battle speed above takes its place when it is on.",
        kind: Kind::Choice(GAME_SPEED_CHOICES),
        source: Source::Stored { default: GAME_SPEED_DEFAULT },
    },
    RowDef {
        key: "gameplay.encounters","""),
("""/// The battle speed's choice in the slot's values""",
 """/// The game speed's tempo in the slot's values, `None` at 1.0x (and when the value is missing or not a choice's).
#[must_use]
pub fn game_tempo(values: &super::Values) -> Option<(u32, u32)> {
    let choice = values
        .get(GAME_SPEED)
        .and_then(|value| usize::try_from(value).ok())
        .filter(|&choice| choice < GAME_SPEED_CHOICES.len())
        .unwrap_or(usize::from(GAME_SPEED_DEFAULT));
    Some(GAME_TEMPOS[choice]).filter(|&(frames, refreshes)| frames != refreshes)
}

/// The battle speed's choice in the slot's values"""),
])
edit("crates/ssd-game/src/gameplay.rs", [
("""    let choice = page::battle_speed(values);
    let tempo = BATTLE_TEMPOS.get(choice.checked_sub(1)?).copied()?;
    (in_battle(wram) && animation_factor(wram, values) == 1).then_some(tempo)""",
 """    if animation_factor(wram, values) != 1 {
        return None;
    }
    let battle = in_battle(wram);
    let choice = page::battle_speed(values);
    if let Some(tempo) = choice.checked_sub(1).and_then(|choice| BATTLE_TEMPOS.get(choice).copied())
        && battle
    {
        return Some(tempo);
    }
    page::game_tempo(values)"""),
])
for rel, extra in (("translations/zh-tw/ui-zh-tw.tsv",
                    "Game speed (music as is)\t遊戲速度（音樂原速）\n"
                    "Runs the whole game from 0.5 to 3 times as fast. The music and the sound effects keep their speed and pitch. In a battle, the battle speed above takes its place when it is on.\t整個遊戲以 0.5 到 3 倍速進行，音樂與音效維持原本的速度與音高。戰鬥中若開啟上方的「戰鬥加速」，以戰鬥加速為準。\n"
                    "0.5x\t×0.5\n1.0x\t×1\n2.5x\t×2.5\n3.0x\t×3\n"),
                   ("translations/zh-hk/ui-zh-hk.tsv",
                    "Game speed (music as is)\t遊戲速度（音樂原速）\n"
                    "Runs the whole game from 0.5 to 3 times as fast. The music and the sound effects keep their speed and pitch. In a battle, the battle speed above takes its place when it is on.\t整個遊戲以 0.5 到 3 倍速進行，音樂與音效維持原本的速度與音高。戰鬥中若開啟上方的「戰鬥加速」，以戰鬥加速為準。\n"
                    "0.5x\t×0.5\n1.0x\t×1\n2.5x\t×2.5\n3.0x\t×3\n")):
    q = root / rel
    t = q.read_text(encoding="utf-8")
    if "Game speed (music as is)" not in t:
        q.write_text(t.rstrip("\n") + "\n" + extra, encoding="utf-8", newline="")

# 4 倍速每次畫面更新要跑 4 幀，追趕上限 4 幀沒有餘裕；放寬到 8。
edit("crates/ssd-app/src/app.rs", [("const CATCH_UP: u32 = 4;", "const CATCH_UP: u32 = 8;")])
# ---- 第十七輪（T60）d：診斷用（環境變數 SSD_DROP_LOG 才啟用，平常不做事）----
# 真機與 Rush 的模擬核心會丟掉「畫面顯示中」寫入 VRAM／OAM 的資料；RetroArch 的 snes9x 核心照收。
# 開啟後把每次被丟掉的寫入（幀、掃描線、位址、觸發的指令位址）印到 stderr，用來找只在 Rush 出現的破圖。
SNES = "third_party/jgenesis/backend/snes-core/src/"
edit(SNES + "lib.rs", [
("pub mod api;\n",
 """pub mod api;

/// Diagnostics, on with the environment variable `SSD_DROP_LOG`: the writes the PPU drops (VRAM outside the blanking,
/// OAM in the active display), printed to stderr with the frame, the line, the address and the instruction last fetched.
pub mod diag {
    use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
    pub static ON: AtomicBool = AtomicBool::new(false);
    pub static PC: AtomicU32 = AtomicU32::new(0);
    pub static FRAME: AtomicU32 = AtomicU32::new(0);
    static LAST: AtomicU32 = AtomicU32::new(u32::MAX);
    pub fn init() {
        if std::env::var_os("SSD_DROP_LOG").is_some() {
            ON.store(true, Ordering::Relaxed);
        }
    }
    #[inline]
    pub fn on() -> bool {
        ON.load(Ordering::Relaxed)
    }
    pub fn dropped(kind: &str, line: u16, address: u16) {
        let pc = PC.load(Ordering::Relaxed);
        let frame = FRAME.load(Ordering::Relaxed);
        let key = pc ^ (frame << 24) ^ if kind == "OAM" { 1 << 23 } else { 0 };
        if LAST.swap(key, Ordering::Relaxed) != key {
            eprintln!("DROP {kind} frame {frame} line {line} addr {address:04X} pc {pc:06X}");
        }
    }
}
"""),
])
edit(SNES + "api.rs", [
("""                        if self.main_cpu.will_fetch_opcode() {
                            self.cpu_counters.opcode_fetches += 1;
                        }""",
 """                        if self.main_cpu.will_fetch_opcode() {
                            self.cpu_counters.opcode_fetches += 1;
                            if crate::diag::on() {
                                let r = self.main_cpu.registers();
                                crate::diag::PC.store(
                                    (u32::from(r.pbr) << 16) | u32::from(r.pc),
                                    std::sync::atomic::Ordering::Relaxed,
                                );
                            }
                        }"""),
("        if self.ppu.tick(master_cycles_elapsed) == PpuTickEffect::FrameComplete {\n",
 "        if self.ppu.tick(master_cycles_elapsed) == PpuTickEffect::FrameComplete {\n            crate::diag::FRAME.fetch_add(1, std::sync::atomic::Ordering::Relaxed);\n"),
("""    ) -> SnesLoadResult<Self> {
        Self::create_from_image(rom, config, coprocessor_roms, save_writer)""",
 """    ) -> SnesLoadResult<Self> {
        crate::diag::init();
        Self::create_from_image(rom, config, coprocessor_roms, save_writer)"""),
])
edit(SNES + "ppu.rs", [
("""            self.vram[vram_addr].set_lsb(value);
            self.line_log.push_vram_write(vram_addr as u16, self.vram[vram_addr]);
        }""",
 """            self.vram[vram_addr].set_lsb(value);
            self.line_log.push_vram_write(vram_addr as u16, self.vram[vram_addr]);
        } else if crate::diag::on() {
            crate::diag::dropped("VRAM", self.state.scanline, self.registers.vram_address);
        }"""),
("""            self.vram[vram_addr].set_msb(value);
            self.line_log.push_vram_write(vram_addr as u16, self.vram[vram_addr]);
        }""",
 """            self.vram[vram_addr].set_msb(value);
            self.line_log.push_vram_write(vram_addr as u16, self.vram[vram_addr]);
        } else if crate::diag::on() {
            crate::diag::dropped("VRAM", self.state.scanline, self.registers.vram_address);
        }"""),
("""    fn handle_active_display_oam_write(&mut self, value: u8) {
""",
 """    fn handle_active_display_oam_write(&mut self, value: u8) {
        if crate::diag::on() {
            crate::diag::dropped("OAM", self.state.scanline, self.registers.oam_address);
        }
"""),
])

# ---- 第十七輪（T60）e：診斷用（環境變數 SSD_VIEW_LOG 才啟用，平常不做事）----
# 16:9 畫面自己變成 4:3：記錄每次「場景分類」與「視窗顯示來源（16:9 圖／4:3 備用圖）」的改變與原因。
edit("crates/ssd-hd/src/world/wide.rs", [
("""    let field_mode = is_field_mode(game_mode);
    if let Some(state) = field
        && field_mode
        && check_field(log, state).is_ok()
        && (trust_map || check_tiles(rom, state, log).is_map())
    {
        return Scene::Field;
    }""",
 """    let field_mode = is_field_mode(game_mode);
    if view_log_on() {
        let why = match field {
            None => "no field state".to_string(),
            Some(_) if !field_mode => format!("game mode {game_mode:02X} not a field mode"),
            Some(state) => match check_field(log, state) {
                Err(error) => format!("check_field: {error} (oam writes {})", log.oam_writes.len()),
                Ok(()) if !(trust_map || check_tiles(rom, state, log).is_map()) => "check_tiles: not the map".to_string(),
                Ok(()) => "field".to_string(),
            },
        };
        view_log("scene", &why);
    }
    if let Some(state) = field
        && field_mode
        && check_field(log, state).is_ok()
        && (trust_map || check_tiles(rom, state, log).is_map())
    {
        return Scene::Field;
    }"""),
("""/// Whether a line shows the Mode 7 plane alone""",
 """/// Diagnostics (`SSD_VIEW_LOG`): whether they are on.
pub fn view_log_on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("SSD_VIEW_LOG").is_some())
}

/// Diagnostics (`SSD_VIEW_LOG`): prints `what` to stderr when it changed for `topic`.
pub fn view_log(topic: &str, what: &str) {
    static LAST: std::sync::Mutex<Vec<(String, String)>> = std::sync::Mutex::new(Vec::new());
    let Ok(mut last) = LAST.lock() else { return };
    match last.iter_mut().find(|(t, _)| t == topic) {
        Some((_, old)) if old == what => {}
        Some((_, old)) => {
            eprintln!("VIEW {topic}: {what}");
            *old = what.to_string();
        }
        None => {
            eprintln!("VIEW {topic}: {what}");
            last.push((topic.to_string(), what.to_string()));
        }
    }
}

/// Whether a line shows the Mode 7 plane alone"""),
])
edit("crates/ssd-app/src/app.rs", [
("""    let shown = match shared {
        Some(shared) => Some((&shared.picture.picture, Some(shared.serial))),
        None => picture.map(|picture| (picture, None)),
    };""",
 """    let shown = match shared {
        Some(shared) => Some((&shared.picture.picture, Some(shared.serial))),
        None => picture.map(|picture| (picture, None)),
    };
    if ssd_hd::world::view_log_on() {
        let what = match (shared.is_some(), picture.is_some()) {
            (true, _) => "the 16:9 picture".to_string(),
            (false, true) => format!(
                "the 4:3 fallback (16:9 picture of frame {:?}, machine at {})",
                hd_view.map(|(frame, _)| *frame),
                machine.frame_count()
            ),
            (false, false) => "the PPU's frame".to_string(),
        };
        ssd_hd::world::view_log("window", &what);
    }"""),
])
edit("crates/ssd-hd/src/world.rs", [
("pub use wide::{\n", "pub use wide::{view_log, view_log_on};\npub use wide::{\n"),
])

# ---- 第十七輪（T60）f：診斷用（環境變數 SSD_AUTOKEYS 才啟用，平常不做事）----
# 視窗模式下在指定的機器幀按 HD 選單的鍵（"幀:menu 指令;..."，指令同 --ui-script 的 menu 行），用來在實機視窗重跑選單流程。
edit("crates/ssd-app/src/app.rs", [
("""    let burst = if state.hd.as_ref().is_some_and(hd::Hd::bursts) { HD_BURST } else { 1 };
    let mut frames_run = 0_u32;""",
 """    auto_keys(state, machine);
    let burst = if state.hd.as_ref().is_some_and(hd::Hd::bursts) { HD_BURST } else { 1 };
    let mut frames_run = 0_u32;"""),
("""/// Ends a window frame: the sound of its frames goes to the device (`send`), then its picture is drawn (`draw`).""",
 """/// Diagnostics (`SSD_AUTOKEYS`, "frame:menu line;..."): the HD menu's keys pressed at the machine frames given, in the
/// window, as the `menu` lines of a UI script.
fn auto_keys(state: &mut WindowState, machine: &Machine) {
    use std::sync::{Mutex, OnceLock};
    static KEYS: OnceLock<Mutex<Vec<(u64, crate::ui_script::MenuCommand)>>> = OnceLock::new();
    let keys = KEYS.get_or_init(|| {
        let mut keys = Vec::new();
        if let Ok(text) = std::env::var("SSD_AUTOKEYS") {
            for item in text.split(';').filter(|item| !item.trim().is_empty()) {
                let Some((frame, line)) = item.split_once(':') else { continue };
                let Ok(frame) = frame.trim().parse::<u64>() else { continue };
                if let Ok(lines) = crate::ui_script::parse(line.trim())
                    && let Some(crate::ui_script::Line { command: crate::ui_script::Command::Menu(menu), .. }) =
                        lines.into_iter().next()
                {
                    keys.push((frame, menu));
                }
            }
        }
        Mutex::new(keys)
    });
    let Ok(mut keys) = keys.lock() else { return };
    let now = machine.frame_count();
    while keys.first().is_some_and(|(frame, _)| *frame <= now) {
        let (frame, menu) = keys.remove(0);
        eprintln!("AUTOKEY frame {now} (at {frame}): {menu:?}");
        let Some(hd) = state.hd.as_mut() else { continue };
        match menu {
            crate::ui_script::MenuCommand::Open => hd.open(),
            crate::ui_script::MenuCommand::Key(key) => hd.key(key, machine.wram()),
            crate::ui_script::MenuCommand::Close => hd.close_menu(),
            _ => {}
        }
    }
}

/// Ends a window frame: the sound of its frames goes to the device (`send`), then its picture is drawn (`draw`)."""),
])

# ---- 第十七輪（T60）g：診斷用 SSD_AUTOKEYS 補充：重播放完即結束重播，之後的視窗如同一般遊玩（遊戲速度等會生效）----
edit("crates/ssd-app/src/app.rs", [
("""    auto_keys(state, machine);
""",
 """    if std::env::var_os("SSD_AUTOKEYS").is_some() && session.playback_over(machine) {
        stop_playback(state, session);
    }
    auto_keys(state, machine);
"""),
])

# ---- 第十七輪（T60）h：診斷用 SSD_AUTOKEYS 補充：每次按鍵印出當下的遊戲速度設定與重播狀態 ----
edit("crates/ssd-app/src/app.rs", [
("""    auto_keys(state, machine);
""",
 """    auto_keys(state, machine);
    if std::env::var_os("SSD_AUTOKEYS").is_some()
        && let Some(hd) = state.hd.as_ref()
    {
        let tempo = hd.driver().battle_tempo(machine.wram());
        ssd_hd::world::view_log(
            "tempo",
            &format!(
                "{tempo:?}, game speed value {:?}, replay active {}",
                hd.driver().options().game.get("gameplay.game_speed"),
                session.is_active()
            ),
        );
    }
"""),
])

# ---- 第十七輪（T60）i：診斷用 SSD_AUTOKEYS 補充：每次按鍵後印出 HD 選單的畫面、幕與選項游標 ----
edit("crates/ssd-app/src/app.rs", [
("""        eprintln!("AUTOKEY frame {now} (at {frame}): {menu:?}");
        let Some(hd) = state.hd.as_mut() else { continue };
        match menu {
            crate::ui_script::MenuCommand::Open => hd.open(),
            crate::ui_script::MenuCommand::Key(key) => hd.key(key, machine.wram()),
            crate::ui_script::MenuCommand::Close => hd.close_menu(),
            _ => {}
        }""",
 """        let Some(hd) = state.hd.as_mut() else { continue };
        match menu {
            crate::ui_script::MenuCommand::Open => hd.open(),
            crate::ui_script::MenuCommand::Key(key) => hd.key(key, machine.wram()),
            crate::ui_script::MenuCommand::Close => hd.close_menu(),
            _ => {}
        }
        let driver = hd.driver();
        let nav = driver.nav();
        eprintln!(
            "AUTOKEY frame {now} (at {frame}): {menu:?} -> screen {:?}, curtain {:?}, options {:?} row {}",
            driver.screen(),
            driver.curtain(),
            nav.options_category(),
            nav.options_row()
        );"""),
])

# ---- 第十七輪（T60）j：診斷用 SSD_AUTOKEYS 補充：一個視窗幀最多按一個鍵，且兩鍵之間至少隔 8 個視窗幀（選單在幕後連跑多幀時不會吞鍵）----
edit("crates/ssd-app/src/app.rs", [
("""    let Ok(mut keys) = keys.lock() else { return };
    let now = machine.frame_count();
    while keys.first().is_some_and(|(frame, _)| *frame <= now) {""",
 """    let Ok(mut keys) = keys.lock() else { return };
    let now = machine.frame_count();
    static GAP: std::sync::atomic::AtomicU32 = std::sync::atomic::AtomicU32::new(0);
    if GAP.load(std::sync::atomic::Ordering::Relaxed) > 0 {
        GAP.fetch_sub(1, std::sync::atomic::Ordering::Relaxed);
        return;
    }
    if keys.first().is_some_and(|(frame, _)| *frame <= now) {
        GAP.store(8, std::sync::atomic::Ordering::Relaxed);"""),
("""        let (frame, menu) = keys.remove(0);
        let Some(hd) = state.hd.as_mut() else { continue };""",
 """        let (frame, menu) = keys.remove(0);
        let Some(hd) = state.hd.as_mut() else { return };"""),
])

# ---- 第十七輪（T60）k：診斷用 SSD_VIEW_LOG 補充：每 120 個視窗幀印出幀數與各階段耗時 ----
edit("crates/ssd-app/src/app.rs", [
("""            pacer.note_cost(frames_run, state.stages.frames());
            stages = state.stages;
            stats_frames += frames_run;""",
 """            pacer.note_cost(frames_run, state.stages.frames());
            stages = state.stages;
            stats_frames += frames_run;
            if ssd_hd::world::view_log_on() {
                use std::sync::Mutex;
                static ACC: Mutex<Option<(Instant, u32, u32, u32, Stages)>> = Mutex::new(None);
                if let Ok(mut acc) = ACC.lock() {
                    let (since, windows, run, asked, sum) =
                        acc.get_or_insert_with(|| (Instant::now(), 0, 0, 0, Stages::default()));
                    *windows += 1;
                    *run += frames_run;
                    *asked += requested;
                    sum.driver += stages.driver;
                    sum.emulate += stages.emulate;
                    sum.history += stages.history;
                    sum.hd += stages.hd;
                    if *windows >= 120 {
                        let wall = since.elapsed().as_secs_f64();
                        eprintln!(
                            "STAGES {windows} window frames {wall:.2} s, {run} frames ({:.1}/s), asked {asked}, tempo {:?}: driver {:.1} emulate {:.1} history {:.1} hd {:.1} ms per frame",
                            f64::from(*run) / wall,
                            pacer.tempo,
                            sum.driver.as_secs_f64() * 1000.0 / f64::from((*run).max(1)),
                            sum.emulate.as_secs_f64() * 1000.0 / f64::from((*run).max(1)),
                            sum.history.as_secs_f64() * 1000.0 / f64::from((*run).max(1)),
                            sum.hd.as_secs_f64() * 1000.0 / f64::from((*run).max(1)),
                        );
                        *acc = None;
                    }
                }
            }"""),
])

# ---- 第十七輪（T60）l：遊戲速度大於 ×1 時，同一視窗幀中不顯示的幀不記錄繪圖紀錄（與快轉相同），聲音照常每幀處理 ----
edit("crates/ssd-app/src/app.rs", [
("""    state.fast_forward = fast_forward;
    let logging = state.hd.is_some() || machine.line_log_enabled();""",
 """    state.fast_forward = fast_forward;
    // The game speed's frames not shown leave no render log either (a fast-forward's do not): the picture is drawn
    // from the frame shown, and each frame's sound is still made
    let thin = frames > 1
        && state.whole_frames
        && !fast_forward
        && !state.step_once
        && machine.breakpoints().is_empty()
        && !state.hd.as_ref().is_some_and(hd::Hd::busy);
    let logging = state.hd.is_some() || machine.line_log_enabled();"""),
("""        if fast_forward {
            machine.set_line_log(logging && shown);
            machine.set_audio_resampling(n == 0 || every_sound);
        }""",
 """        if fast_forward {
            machine.set_line_log(logging && shown);
            machine.set_audio_resampling(n == 0 || every_sound);
        } else if thin {
            machine.set_line_log(logging && shown);
        }"""),
])

# ---- 第十七輪（T60）m：診斷用 SSD_TEMPO_REPLAY：播放重播時也套用遊戲速度（只供畫面測試，重播可能因此走樣）----
edit("crates/ssd-app/src/app.rs", [
("""    battle_tempo.filter(|_| multiplier == 1 && !replay_active)""",
 """    let replay_active = replay_active && std::env::var_os("SSD_TEMPO_REPLAY").is_none();
    battle_tempo.filter(|_| multiplier == 1 && !replay_active)"""),
])

# ---- 第十七輪（T60）n：診斷用 SSD_AUTOPAD＝「起始幀:按鍵檔」：重播結束後，由檔案（逗號分隔的按鍵位元）依幀提供手把輸入 ----
edit("crates/ssd-app/src/app.rs", [
("""    auto_keys(state, machine);
""",
 """    auto_keys(state, machine);
    let pad = auto_pad(machine, session).unwrap_or(pad);
"""),
("""/// Ends a window frame: the sound of its frames goes to the device (`send`), then its picture is drawn (`draw`).""",
 """/// The joypad `SSD_AUTOPAD` ("frame:file", the file's comma-separated button bits one per frame from that frame)
/// holds for the frame about to run, once no replay plays (diagnostics only).
fn auto_pad(machine: &Machine, session: &Session) -> Option<Joypad> {
    use std::sync::OnceLock;
    static PADS: OnceLock<Option<(u64, Vec<u16>)>> = OnceLock::new();
    let (start, bits) = PADS
        .get_or_init(|| {
            let spec = std::env::var("SSD_AUTOPAD").ok()?;
            let (start, path) = spec.split_once(':')?;
            let text = std::fs::read_to_string(path).ok()?;
            let bits = text.split(',').filter_map(|x| x.trim().parse::<u16>().ok()).collect();
            Some((start.parse().ok()?, bits))
        })
        .as_ref()?;
    if session.is_playing() {
        return None;
    }
    let at = machine.frame_count().checked_sub(*start)?;
    let bits = *bits.get(usize::try_from(at).ok()?)?;
    Some(ssd_oracle::joypad_from_bits(bits))
}

/// Ends a window frame: the sound of its frames goes to the device (`send`), then its picture is drawn (`draw`)."""),
])

# ---- 第十七輪（T60）o：診斷用 SSD_TEMPO_FORCE＝「幀數,畫面更新數」：重播結束後強制套用該速度（只供畫面測試）----
edit("crates/ssd-app/src/app.rs", [
("""    let replay_active = replay_active && std::env::var_os("SSD_TEMPO_REPLAY").is_none();
    battle_tempo.filter(|_| multiplier == 1 && !replay_active)""",
 """    let replay_active = replay_active && std::env::var_os("SSD_TEMPO_REPLAY").is_none();
    let forced = std::env::var("SSD_TEMPO_FORCE").ok().and_then(|spec| {
        let (frames, refreshes) = spec.split_once(',')?;
        Some((frames.trim().parse().ok()?, refreshes.trim().parse().ok()?))
    });
    let battle_tempo = if replay_active { battle_tempo } else { forced.or(battle_tempo) };
    battle_tempo.filter(|_| multiplier == 1 && !replay_active)"""),
])

# ---- 第十七輪（T60）p：診斷用 SSD_READ_SETTINGS：不寫檔的執行（重播等）也讀取本機設定與存檔欄選項檔（只供測試）----
edit("crates/ssd-app/src/options.rs", [
("""pub fn read_slots() -> anyhow::Result<SlotOptions> {
    if !paths::persists() {""",
 """pub fn read_slots() -> anyhow::Result<SlotOptions> {
    if !paths::persists() && std::env::var_os("SSD_READ_SETTINGS").is_none() {"""),
("""pub fn read_settings() -> anyhow::Result<Values> {
    if !paths::persists() {""",
 """pub fn read_settings() -> anyhow::Result<Values> {
    if !paths::persists() && std::env::var_os("SSD_READ_SETTINGS").is_none() {"""),
])

# ---- 第十七輪（T60）q：診斷用 SSD_PEEK：每幀讀指定的工作 RAM 位址（逗號分隔的十六進位），值改變時印出（預設關閉）----
edit("crates/ssd-app/src/replay_io.rs", [
("""        match (&mut self.recorder, &self.playback) {
            // Recording runs without hooks: the frame's joypad held for the frame is exact.""",
 """        let result = self.run_frame_inner(machine, live, audio);
        /// SSD_PEEK (diagnostics): the work RAM bytes listed (hex offsets in bank 7E, comma-separated), printed with the frame
        /// whenever one of them changes.
        fn peek_log(machine: &Machine) {
            use std::sync::{Mutex, OnceLock};
            static ADDRS: OnceLock<Vec<usize>> = OnceLock::new();
            static LAST: Mutex<Vec<u8>> = Mutex::new(Vec::new());
            let addrs = ADDRS.get_or_init(|| {
                std::env::var("SSD_PEEK")
                    .map(|v| v.split(',').filter_map(|a| usize::from_str_radix(a.trim(), 16).ok()).collect())
                    .unwrap_or_default()
            });
            if addrs.is_empty() {
                return;
            }
            let wram = machine.wram();
            let now: Vec<u8> = addrs.iter().map(|&a| wram.get(a).copied().unwrap_or(0)).collect();
            let Ok(mut last) = LAST.lock() else { return };
            if *last != now {
                let text: Vec<String> = addrs.iter().zip(&now).map(|(a, v)| format!("{a:04X}={v:02X}")).collect();
                eprintln!("PEEK frame {}: {}", machine.frame_count(), text.join(" "));
                *last = now;
            }
        }
        peek_log(machine);
        result
    }

    fn run_frame_inner(
        &mut self,
        machine: &mut Machine,
        live: Joypad,
        audio: &mut dyn AudioSink,
    ) -> Result<(), OracleError> {
        match (&mut self.recorder, &self.playback) {
            // Recording runs without hooks: the frame's joypad held for the frame is exact."""),
])

# ---- 第十七輪（T60）r：16:9 不再因「能力」而變 4:3 ----
# 原版的能力頁（選單畫面 7）把主迴圈狀態 $24 設成 3，關掉後不改回，回到地圖仍維持 3，直到下次換地圖或戰鬥
# （實測：狀態 3 下隊伍照常行走、鏡頭照常移動）。寬畫面只把 0／5／6 當作地圖，於是之後一直以 4:3 畫地圖。
# 修正：在地圖上（前一幀是地圖狀態）由能力頁進入狀態 3 時記住，狀態 3 持續期間一律當作原本的地圖狀態；
# 狀態離開 3 就清除。劇情等其他途徑進入的狀態 3 不受影響。
edit("crates/ssd-hd/src/world/wide.rs", [
("""    /// The main loop's state and the field variables at the end of the last frame noted.
    ended: Option<Started>,""",
 """    /// The main loop's state and the field variables at the end of the last frame noted.
    ended: Option<Started>,
    /// The field state the map was in when the original's Status page put the main loop in state 3 (which it leaves
    /// as it is when the page closes, while the party walks the map again), until the state is no longer 3.
    status_map: Option<u8>,"""),
("""            ended: None,
            skipped: None,
            text: None,
            shared: None,""",
 """            ended: None,
            status_map: None,
            skipped: None,
            text: None,
            shared: None,"""),
("""        let rom = Rom(&self.rom);
        let current = (
            wram[GAME_MODE],
            FieldState::from_wram(wram).map(|state| state.in_room(rom)),""",
 """        let mode = self.map_mode(wram);
        let rom = Rom(&self.rom);
        let current = (
            mode,
            FieldState::from_wram(wram).map(|state| FieldState { game_mode: mode, ..state }.in_room(rom)),"""),
("""        self.ended.replace(current.clone()).unwrap_or(current)
    }
}""",
 """        self.ended.replace(current.clone()).unwrap_or(current)
    }

    /// The main loop's state as the wide view takes it: the original's Status page (menu screen 7) sets state 3 and
    /// does not set it back when it closes, so the map it goes back to stays in state 3, where the party walks as in
    /// the field state it left. A state 3 entered from the map on the Status page is that field state until the main
    /// loop leaves state 3 (a map change, a battle); a state 3 entered any other way (a scene) is as it is.
    fn map_mode(&mut self, wram: &[u8]) -> u8 {
        const STATUS_MODE: u8 = 0x03;
        const MENU_SCREEN: usize = 0x0D5F;
        const STATUS_SCREEN: u8 = 7;
        let mode = wram[GAME_MODE];
        if mode & 0x7F != STATUS_MODE {
            self.status_map = None;
            return mode;
        }
        if self.status_map.is_none() && wram.get(MENU_SCREEN) == Some(&STATUS_SCREEN) {
            let before = self.ended.as_ref().map(|(mode, _, _)| *mode);
            self.status_map = before.filter(|&mode| is_field_mode(mode)).map(|mode| mode & 0x7F);
        }
        self.status_map.unwrap_or(mode)
    }
}"""),
])

# ---- 第十七輪（T60）s：HD 畫面頓挫與音樂斷續 ----
# 實測（使用者現行引擎，3.5 分鐘實機視窗）：「延遲：平滑」每幀都等背景執行緒畫完 HD 畫面；偶爾一張畫面要 100 ms 以上
# （例如載入一塊 HD 美術），主迴圈就整整停住：畫面卡一下、模擬停住、聲音佇列被吃光，之後佇列只能以 0.5% 的速度慢慢回補
# （約一分鐘），期間任何小延遲都造成斷音。修正：等候設上限（20 ms，正常畫面約 0.1～8 ms，完全不受影響）；
# 超過就先沿用上一張畫面、遊戲與聲音照常進行，下一幀再取用畫好的畫面。
edit("crates/ssd-hd/src/world/wide.rs", [
("""        let previous = match self.settle(wait) {
            Settled::Busy => return None,""",
 """        let previous = match self.settle_within(wait) {
            Settled::Busy => return None,"""),
("""    fn renderer(&mut self) -> &mut WideRenderer {
        // (a picture still in the background is thrown away)""",
 """    /// [`WideRun::settle`] for the pictures drawn ahead: a wait is cut at [`AHEAD_WAIT`], past which the drawing is
    /// left to finish in the background (the window keeps its last picture one window frame more, and the game and its
    /// sound go on) instead of holding the main loop, the emulation and the sound queue with it.
    fn settle_within(&mut self, wait: bool) -> Settled {
        if !(wait && self.drawing) {
            return self.settle(wait);
        }
        let worker = self.worker.as_ref().expect("a picture in the background has its worker");
        let done = match worker.done.recv_timeout(AHEAD_WAIT) {
            Ok(done) => Some(done),
            Err(std::sync::mpsc::RecvTimeoutError::Timeout) => return Settled::Busy,
            Err(std::sync::mpsc::RecvTimeoutError::Disconnected) => None,
        };
        let (renderer, picture) = done.expect("the drawing in the background panicked");
        self.drawing = false;
        self.renderer = Some(renderer);
        if picture.is_some() {
            self.note_cost(true);
        }
        Settled::Done(picture)
    }

    fn renderer(&mut self) -> &mut WideRenderer {
        // (a picture still in the background is thrown away)"""),
("""struct Worker {
    jobs: std::sync::mpsc::Sender<DrawJob>,""",
 """/// The longest a picture drawn ahead is waited for (see [`WideRun::settle_within`]): a usual picture takes well under
/// it; a slow one (an art load) is shown when it is done instead of stalling the window frame.
const AHEAD_WAIT: std::time::Duration = std::time::Duration::from_millis(20);

struct Worker {
    jobs: std::sync::mpsc::Sender<DrawJob>,"""),
])

# ---- 第十七輪（T60）t：診斷＋試驗（開場拉帝茲特寫上方色條）----
# 現象：開場每 8 幀，遊戲的 NMI 做完較多傳輸後才在第 1 條掃描線中途關掉強制空白，該幀第 5～7 線右側出現一排精靈碎片
# （Rush 核心的原生畫面就有；RetroArch 沒有）。Rush 核心照硬體模型：顯示中關掉強制空白時，精靈掃描從「目前 OAM 位址」接續。
# SSD_DROP_LOG 開啟時印出每次顯示中關掉強制空白的狀態；SSD_FB_RELOAD 開啟時，關掉的當下先把 OAM 位址重載成設定值（試驗）。
edit(SNES + "lib.rs", [
("""    pub static FRAME: AtomicU32 = AtomicU32::new(0);
""",
 """    pub static FRAME: AtomicU32 = AtomicU32::new(0);
    pub static FB_RELOAD: AtomicBool = AtomicBool::new(false);
    #[inline]
    pub fn fb_reload() -> bool {
        FB_RELOAD.load(Ordering::Relaxed)
    }
"""),
("""        if std::env::var_os("SSD_DROP_LOG").is_some() {
            ON.store(true, Ordering::Relaxed);
        }""",
 """        if std::env::var_os("SSD_DROP_LOG").is_some() {
            ON.store(true, Ordering::Relaxed);
        }
        if std::env::var_os("SSD_FB_RELOAD").is_some() {
            FB_RELOAD.store(true, Ordering::Relaxed);
        }"""),
])
edit(SNES + "ppu/sprites.rs", [
("""        let oam_idx = ((self.registers.oam_address >> 1) & 0x7F) as u8;
        match dot {
            0..=255 => {""",
 """        if crate::diag::on() {
            eprintln!(
                "FBOFF frame {} line {} dot {dot} oam {:04X} reload {:04X} prio {:?}",
                crate::diag::FRAME.load(std::sync::atomic::Ordering::Relaxed),
                self.sprites.line,
                self.registers.oam_address,
                self.registers.oam_address_reload_value,
                self.registers.obj_priority_mode
            );
        }
        if crate::diag::fb_reload() {
            self.registers.reload_oam_address();
        }
        let oam_idx = ((self.registers.oam_address >> 1) & 0x7F) as u8;
        match dot {
            0..=255 => {"""),
])

# ---- 第十七輪（T60）u：診斷用 SSD_DMA_FRAMES＝「起幀-訖幀」（需同時開 SSD_DROP_LOG）：印出這些幀的每次 DMA 與 $2100 寫入 ----
edit(SNES + "lib.rs", [
("""    pub static FB_RELOAD: AtomicBool = AtomicBool::new(false);
""",
 """    pub static FB_RELOAD: AtomicBool = AtomicBool::new(false);
    pub static LINE: AtomicU32 = AtomicU32::new(0);
    pub static TRACE_FROM: AtomicU32 = AtomicU32::new(u32::MAX);
    pub static TRACE_TO: AtomicU32 = AtomicU32::new(0);
    /// Whether the frame now running is one `SSD_DMA_FRAMES` asks to trace.
    pub fn tracing() -> bool {
        let frame = FRAME.load(Ordering::Relaxed);
        on() && frame >= TRACE_FROM.load(Ordering::Relaxed) && frame <= TRACE_TO.load(Ordering::Relaxed)
    }
"""),
("""        if std::env::var_os("SSD_FB_RELOAD").is_some() {""",
 """        if let Some((from, to)) = std::env::var("SSD_DMA_FRAMES").ok().and_then(|v| {
            let (a, b) = v.split_once('-')?;
            Some((a.trim().parse::<u32>().ok()?, b.trim().parse::<u32>().ok()?))
        }) {
            TRACE_FROM.store(from, Ordering::Relaxed);
            TRACE_TO.store(to, Ordering::Relaxed);
        }
        if std::env::var_os("SSD_FB_RELOAD").is_some() {"""),
])
edit(SNES + "ppu/sprites.rs", [
("""    pub(super) fn sprites_start_new_line(&mut self, scanline: u16, interlaced_odd_frame: bool) {
""",
 """    pub(super) fn sprites_start_new_line(&mut self, scanline: u16, interlaced_odd_frame: bool) {
        crate::diag::LINE.store(u32::from(scanline), std::sync::atomic::Ordering::Relaxed);
"""),
])
edit(SNES + "memory.rs", [
("""                self.active_gpdma_channels = array::from_fn(|i| value.bit(i as u8));
""",
 """                self.active_gpdma_channels = array::from_fn(|i| value.bit(i as u8));
                if value != 0 && crate::diag::tracing() {
                    for ch in (0..8).filter(|&ch| value.bit(ch as u8)) {
                        eprintln!(
                            "DMA frame {} line {} pc {:06X} ch {ch} b 21{:02X} a {:02X}:{:04X} n {:04X} dir {:?}",
                            crate::diag::FRAME.load(std::sync::atomic::Ordering::Relaxed),
                            crate::diag::LINE.load(std::sync::atomic::Ordering::Relaxed),
                            crate::diag::PC.load(std::sync::atomic::Ordering::Relaxed),
                            self.dma_bus_b_address[ch],
                            self.dma_bank[ch],
                            self.gpdma_current_address[ch],
                            self.gpdma_byte_counter[ch],
                            self.dma_direction[ch]
                        );
                    }
                }
"""),
])
edit(SNES + "ppu/registers.rs", [
("""        let prev_forced_blanking = self.forced_blanking;
        let prev_brightness = self.brightness;
""",
 """        let prev_forced_blanking = self.forced_blanking;
        let prev_brightness = self.brightness;
        if crate::diag::tracing() {
            eprintln!(
                "INIDISP frame {} line {} pc {:06X} value {value:02X}",
                crate::diag::FRAME.load(std::sync::atomic::Ordering::Relaxed),
                crate::diag::LINE.load(std::sync::atomic::Ordering::Relaxed),
                crate::diag::PC.load(std::sync::atomic::Ordering::Relaxed)
            );
        }
"""),
])

# ---- 第十七輪（T60）v：診斷＋試驗 SSD_FB_MODE（blank／full）：顯示中關掉強制空白時精靈掃描的處理方式；SSD_DMA_FRAMES 範圍內印出關掉後 10 線的精靈掃描結果 ----
edit(SNES + "lib.rs", [
("""    pub static LINE: AtomicU32 = AtomicU32::new(0);
""",
 """    pub static LINE: AtomicU32 = AtomicU32::new(0);
    pub static FB_LINE: AtomicU32 = AtomicU32::new(u32::MAX);
    /// 0: as the hardware model (resume from the OAM address); 1: no scan for the rest of the line; 2: the whole line scanned from the start.
    pub static FB_MODE: AtomicU32 = AtomicU32::new(0);
"""),
("""        if std::env::var_os("SSD_FB_RELOAD").is_some() {""",
 """        match std::env::var("SSD_FB_MODE").as_deref() {
            Ok("blank") => FB_MODE.store(1, Ordering::Relaxed),
            Ok("full") => FB_MODE.store(2, Ordering::Relaxed),
            _ => {}
        }
        if std::env::var_os("SSD_FB_RELOAD").is_some() {"""),
])
edit(SNES + "ppu/sprites.rs", [
("""        crate::diag::LINE.store(u32::from(scanline), std::sync::atomic::Ordering::Relaxed);
""",
 """        crate::diag::LINE.store(u32::from(scanline), std::sync::atomic::Ordering::Relaxed);
        if crate::diag::tracing() {
            let fb = crate::diag::FB_LINE.load(std::sync::atomic::Ordering::Relaxed);
            if u32::from(scanline) > fb && u32::from(scanline) <= fb.saturating_add(10) {
                eprintln!(
                    "SPR frame {} line {} scanned {:?} tiles {}",
                    crate::diag::FRAME.load(std::sync::atomic::Ordering::Relaxed),
                    scanline,
                    self.sprites.scanned_oam_idxs,
                    self.sprites.fetched_tiles.len()
                );
            }
        }
"""),
("""        if crate::diag::fb_reload() {
            self.registers.reload_oam_address();
        }""",
 """        if crate::diag::fb_reload() {
            self.registers.reload_oam_address();
        }
        crate::diag::FB_LINE.store(u32::from(self.sprites.line), std::sync::atomic::Ordering::Relaxed);
        match crate::diag::FB_MODE.load(std::sync::atomic::Ordering::Relaxed) {
            1 if dot < 256 => {
                self.sprites.state = SpriteState::Blank;
                return;
            }
            2 if dot < 256 => {
                let start = match self.registers.obj_priority_mode {
                    ObjPriorityMode::Normal => 0,
                    ObjPriorityMode::Rotate => ((self.registers.oam_address_reload_value >> 1) & 0x7F) as u8,
                };
                self.sprites.scanned_oam_idxs.clear();
                self.sprites.dot = 0;
                self.sprites.state = SpriteState::Evaluation { oam_idx: start };
                self.progress_sprite_evaluation(dot);
                return;
            }
            _ => {}
        }"""),
])

# ---- 第十七輪（T60）w：診斷用：SSD_DMA_FRAMES 範圍內，印出第 0～19 條掃描線上的 PPU 暫存器寫入（位址、值、指令位址）----
edit(SNES + "ppu.rs", [
("""        let scanline = self.state.scanline;
        match address & 0xFF {
            0x00 => {
                let new_forced_blanking = value.bit(7);""",
 """        let scanline = self.state.scanline;
        if scanline < 20 && crate::diag::tracing() && !matches!(address & 0xFF, 0x04 | 0x18 | 0x19 | 0x22) {
            eprintln!(
                "REG frame {} line {} dot {} 21{:02X}={value:02X} pc {:06X}",
                crate::diag::FRAME.load(std::sync::atomic::Ordering::Relaxed),
                scanline,
                self.state.scanline_master_cycles / 4,
                address & 0xFF,
                crate::diag::PC.load(std::sync::atomic::Ordering::Relaxed)
            );
        }
        match address & 0xFF {
            0x00 => {
                let new_forced_blanking = value.bit(7);"""),
])
edit(SNES + "memory.rs", [
("""                self.active_gpdma_channels = array::from_fn(|i| value.bit(i as u8));
""",
 """                self.active_gpdma_channels = array::from_fn(|i| value.bit(i as u8));
                if value != 0 && crate::diag::tracing() {
                    eprintln!("MDMAEN frame {} line {} value {value:02X}", crate::diag::FRAME.load(std::sync::atomic::Ordering::Relaxed), crate::diag::LINE.load(std::sync::atomic::Ordering::Relaxed));
                }
"""),
("""            0x420C => {
                // HDMAEN: Select HBlank DMA channels""",
 """            0x420C if crate::diag::tracing() && { eprintln!("HDMAEN frame {} line {} value {value:02X}", crate::diag::FRAME.load(std::sync::atomic::Ordering::Relaxed), crate::diag::LINE.load(std::sync::atomic::Ordering::Relaxed)); false } => {}
            0x420C => {
                // HDMAEN: Select HBlank DMA channels"""),
])

# ---- 第十七輪（T60）x：畫面強制關閉時的一般 DMA 每位元組 2 個主時脈（原 8）。模組的 VRAM 佇列在強制關閉下傳送，
#      傳得慢會把開畫面拖到下一格頂端（開頭拉帝茲特寫的色條）；預算不變，只是傳完得早。SSD_FB_DMA=slow 還原 ----
edit(SNES + "lib.rs", [
("""    pub static TRACE_TO: AtomicU32 = AtomicU32::new(0);
""",
 """    pub static TRACE_TO: AtomicU32 = AtomicU32::new(0);
    /// The master cycles a GPDMA byte costs while the screen is forced blank (8 as the hardware)
    pub static FB_DMA_CYCLES: AtomicU32 = AtomicU32::new(2);
    #[inline]
    pub fn fb_dma_cycles() -> u64 {
        FB_DMA_CYCLES.load(Ordering::Relaxed).into()
    }
"""),
("""        if std::env::var_os("SSD_FB_RELOAD").is_some() {""",
 """        if std::env::var("SSD_FB_DMA").as_deref() == Ok("slow") {
            FB_DMA_CYCLES.store(8, Ordering::Relaxed);
        }
        if std::env::var_os("SSD_FB_RELOAD").is_some() {"""),
])
edit(SNES + "ppu.rs", [
("""    pub fn vblank_flag(&self) -> bool {""",
 """    pub fn forced_blanking(&self) -> bool {
        self.registers.forced_blanking
    }

    pub fn vblank_flag(&self) -> bool {"""),
])
edit(SNES + "memory/dma.rs", [
("""            // 8 cycles per byte
            let mut cycles = 8;
""",
 """            // 8 cycles per byte; fewer while the screen is forced blank (see `diag::fb_dma_cycles`)
            let mut cycles = if bus.ppu.forced_blanking() { crate::diag::fb_dma_cycles() } else { 8 };
"""),
])

# ---- 第十七輪（T60）y：診斷用：SSD_VRAM_DUMP="格數:路徑" 在那一格畫完時寫出 VRAM、CGRAM、OAM 與精靈圖塊位址（預設關閉）----
edit(SNES + "ppu.rs", [
("""    pub fn forced_blanking(&self) -> bool {""",
 """    /// Diagnostics: VRAM (words, little endian), CGRAM, OAM low and high, then the OBJ tile base and gap words
    pub fn diag_dump(&self, path: &str) {
        let mut out = Vec::new();
        out.extend(self.vram.iter().flat_map(|w| w.to_le_bytes()));
        out.extend(self.cgram.iter().flat_map(|w| w.to_le_bytes()));
        out.extend(self.oam_low.iter().flat_map(|w| w.to_le_bytes()));
        out.extend(self.oam_high.iter().copied());
        out.extend(self.registers.obj_tile_base_address.to_le_bytes());
        out.extend(self.registers.obj_tile_gap_size.to_le_bytes());
        if let Err(error) = std::fs::write(path, out) {
            eprintln!("VRAM dump {path}: {error}");
        }
    }

    pub fn forced_blanking(&self) -> bool {"""),
])
edit(SNES + "api.rs", [
("""            crate::diag::FRAME.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
""",
 """            let done = crate::diag::FRAME.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
            if let Ok(spec) = std::env::var("SSD_VRAM_DUMP") {
                if let Some((frame, path)) = spec.split_once(':') {
                    if frame.trim().parse::<u32>().ok() == Some(done) {
                        self.ppu.diag_dump(path);
                    }
                }
            }
"""),
])

# ---- 第十七輪（T60）z：HD 選單幕後連跑的幀數改以時間為限（每個視窗幀最多約 8 ms），不再一次跑完 ----
# 筆電實測紀錄（last-run.log）：開選單、卡片（輔助卡「達爾」等）時幕後一次連跑 32～128 幀，每幀模擬約 6 ms，
# 視窗整整停住 200～800 ms，聲音佇列被吃光（dry），畫面與音樂一頓一頓。改成：超過時間預算就留到下一個視窗幀繼續，
# 遊戲幀的順序與按鍵完全不變（只是分散到多個視窗幀），快的電腦照樣一幀內跑完。
edit("crates/ssd-app/src/app.rs", [
("""    let mut rounds = 0_u32;
    for round in 0..burst {
        if round > 0 && !state.hd.as_ref().is_some_and(hd::Hd::bursts) {
            break;
        }""",
 """    let mut rounds = 0_u32;
    let burst_began = std::time::Instant::now();
    for round in 0..burst {
        if round > 0 && !state.hd.as_ref().is_some_and(hd::Hd::bursts) {
            break;
        }
        // (a window frame gives the burst at most HD_BURST_BUDGET: the rest runs in the next window frames, so the
        // window, the picture and the sound queue never stall on a slow machine)
        if round > 0 && burst_began.elapsed() >= HD_BURST_BUDGET {
            break;
        }"""),
("""const HD_BURST: u32 = 64;""",
 """const HD_BURST: u32 = 64;
/// The longest one window frame runs an HD plan's frames for (see [`HD_BURST`]).
const HD_BURST_BUDGET: std::time::Duration = std::time::Duration::from_millis(8);"""),
])

# ---- 第十七輪（T60）za：紀錄檔每 5 秒寫一行視窗節奏（視窗幀數、遊戲幀數、每個視窗幀的計算／送出畫面／等待時間的平均與最大）----
# 筆電紀錄顯示有時整段只有每秒約 24 個視窗幀、卻沒有任何單幀超過 100 ms：要知道時間花在哪（送出畫面、等待、或其他）。
edit("crates/ssd-app/src/app.rs", [
("""        pacer.wait(multiplier, requested, env.verify.is_some());
    }
    Ok(())
}""",
 """        let waiting = Instant::now();
        pacer.wait(multiplier, requested, env.verify.is_some());
        pacing_note(cost.total, stages.frames(), present, waiting.elapsed(), frames_run);
    }
    Ok(())
}

/// The pacing of the window, summed up in the log every 5 s: window frames, game frames, and for a window frame the
/// time of its work (the game's frames and its picture), of the present, of the pacer's wait, average and most.
fn pacing_note(total: Duration, work: Duration, present: Duration, wait: Duration, run: u32) {
    use std::sync::Mutex;
    #[derive(Default)]
    struct Acc {
        since: Option<Instant>,
        windows: u32,
        frames: u32,
        sums: [f64; 4],
        most: [f64; 4],
    }
    static ACC: Mutex<Option<Acc>> = Mutex::new(None);
    let Ok(mut guard) = ACC.lock() else { return };
    let acc = guard.get_or_insert_with(Acc::default);
    let since = *acc.since.get_or_insert_with(Instant::now);
    acc.windows += 1;
    acc.frames += run;
    let parts = [work, present, total.saturating_sub(work + present), wait];
    for (index, part) in parts.iter().enumerate() {
        let part = part.as_secs_f64() * 1000.0;
        acc.sums[index] += part;
        acc.most[index] = acc.most[index].max(part);
    }
    let wall = since.elapsed().as_secs_f64();
    if wall >= 5.0 {
        let n = f64::from(acc.windows.max(1));
        log::info!(
            "pacing: {} window frames ({:.1}/s), {} game frames ({:.1}/s) in {:.1} s; a window frame: work {:.1} (most {:.1}), present {:.1} (most {:.1}), rest {:.1} (most {:.1}), wait {:.1} (most {:.1}) ms",
            acc.windows,
            f64::from(acc.windows) / wall,
            acc.frames,
            f64::from(acc.frames) / wall,
            wall,
            acc.sums[0] / n,
            acc.most[0],
            acc.sums[1] / n,
            acc.most[1],
            acc.sums[2] / n,
            acc.most[2],
            acc.sums[3] / n,
            acc.most[3],
        );
        *guard = None;
    }
}"""),
])

# ---- zb：HD 選單蓋住畫面（幕已拉起、沒有按鍵計畫在跑）時，不再每個視窗幀於主執行緒重畫背後的 HD 遊戲畫面，沿用上一張 ----
# 筆電紀錄：選單開著時每個視窗幀 hd 20～30 ms（picture drawn on the window's thread），視窗只剩約 20 幀、聲音斷續。
edit("crates/ssd-app/src/app.rs", [
("""fn draw_shown(state: &mut WindowState, machine: &Machine) {
    let drawn = Instant::now();
    let draw = if state.fast_forward {""",
 """fn draw_shown(state: &mut WindowState, machine: &Machine) {
    let drawn = Instant::now();
    if menu_covers(state) {
        if let Some((frame, _)) = state.hd_view.as_mut() {
            *frame = machine.frame_count();
        }
        state.stages.hd += drawn.elapsed();
        return;
    }
    let draw = if state.fast_forward {"""),
("""/// Whether the picture of the frame just run is drawn while the next window frame runs and shown then (Latency""",
 """/// Whether an HD menu has the screen and stands still (its curtain up, no press under way): the picture behind it is
/// the one it opened over, so the game's frames under it are not drawn again (each cost a slow machine a whole window
/// frame on the window's thread). A picture still drawn in the background, a screenshot or a step draws as before.
fn menu_covers(state: &WindowState) -> bool {
    state.scaled.is_some()
        && state.hd_view.is_some()
        && state.continuous
        && !state.step_once
        && state.shot.is_none()
        && state.hd.as_ref().is_some_and(|hd| {
            hd.driver().curtain() == Curtain::Up && !hd.busy() && !hd.drawing()
        })
}

/// Whether the picture of the frame just run is drawn while the next window frame runs and shown then (Latency"""),
])

# ---- zc：選單「速度」改成「遊戲速度」六段（0.5、1、1.5、2、2.5、3；2026-12-12 使用者指定），訊息固定普通速度 ----
# ROM（fix_speedmenu.py）：原版畫面 9 開啟時游標取 7F:F2F4，按 A 把「游標|$80」寫進 7F:F2F4，訊息速度固定 2。
# 引擎：每幀把遊戲速度選項寫到 7F:F2F4；看到 bit7 就改選項。HD 的「速度」畫面改成六段，不再預覽訊息。
for rel in ("translations/zh-tw/zh-tw.tsv", "translations/zh-hk/zh-hk.tsv"):
    q = root / rel
    t = q.read_text(encoding="utf-8")
    BS = chr(92)
    old = "block:0x04	訊息速度" + BS + "n快　　　　慢" + BS + "n１　２　３　４　５	"
    assert old in t, rel
    t = t.replace(old, "block:0x04	遊戲速度" + BS + "n慢　　　　　快" + BS + "n0.5  1  1.5   2 2.5  3	")
    q.write_text(t, encoding="utf-8", newline="")
for rel in ("translations/zh-tw/ui-zh-tw.tsv", "translations/zh-hk/ui-zh-hk.tsv"):
    q = root / rel
    t = q.read_text(encoding="utf-8")
    if "\nGame speed\t" not in t:
        t = t.rstrip("\n") + "\nGame speed\t遊戲速度\n" \
            "The speed of the whole game, 0.5 to 3 times. Messages are written at Normal speed. Also in Options > Gameplay.\t" \
            "整個遊戲的速度（0.5～3 倍），訊息以普通速度顯示。\n"
        q.write_text(t, encoding="utf-8", newline="")
edit("crates/ssd-menus/src/screens/text.rs", [
("""/// The speeds the original offers.
pub const SPEEDS: u8 = 5;
/// The speed the game starts with (the middle one).
pub const DEFAULT_SPEED: u8 = 2;""",
 """/// The game speeds offered (the Gameplay page's Game speed: 0.5x to 3x).
pub const SPEEDS: u8 = 6;
/// The speed the game starts with (1x).
pub const DEFAULT_SPEED: u8 = 1;
/// The labels of the speeds, left (slow) to right (fast).
const SPEED_LABELS: [&str; 6] = ["0.5", "1", "1.5", "2", "2.5", "3"];"""),
("""const BAR_LEFT: f32 = 328.0;
const BAR_STEP: f32 = 126.0;
const BAR_WIDTH: f32 = 120.0;""",
 """const BAR_LEFT: f32 = 328.0;
const BAR_STEP: f32 = 105.0;
const BAR_WIDTH: f32 = 99.0;"""),
("""    list.text(LEFT, 129.0, "Text speed", LARGE_TEXT, palette::BLACK, Align::Left);""",
 """    list.text(LEFT, 129.0, "Game speed", LARGE_TEXT, palette::BLACK, Align::Left);"""),
("""    speeds(&mut list, view.speed);
    preview(&mut list, *view);
    list.push(Op::Window { rect: HELP_WINDOW });
    list.text(
        LEFT,
        557.0,
        "How fast messages are written. Also in Options > Gameplay.",""",
 """    speeds(&mut list, view.speed);
    list.push(Op::Window { rect: HELP_WINDOW });
    list.text(
        LEFT,
        557.0,
        "The speed of the whole game, 0.5 to 3 times. Messages are written at Normal speed. Also in Options > Gameplay.","""),
("""        list.text(centre, 278.0, &(index + 1).to_string(), NUMBER_TEXT, colour, Align::Centre);
    }
    let last = BAR_LEFT + BAR_STEP * f32::from(SPEEDS - 1) + BAR_WIDTH;
    list.text(BAR_LEFT, 316.0, "Fast", SMALL_TEXT, palette::DARK_RED, Align::Left);
    let middle = BAR_LEFT + BAR_STEP * f32::from(DEFAULT_SPEED) + BAR_WIDTH / 2.0;
    list.text(middle, 316.0, "Default", SMALL_TEXT, palette::DARK_RED, Align::Centre);
    list.text(last, 316.0, "Slow", SMALL_TEXT, palette::DARK_RED, Align::Right);
}""",
 """        list.text(centre, 278.0, SPEED_LABELS[usize::from(index)], NUMBER_TEXT, colour, Align::Centre);
    }
    let last = BAR_LEFT + BAR_STEP * f32::from(SPEEDS - 1) + BAR_WIDTH;
    list.text(BAR_LEFT, 316.0, "Slow", SMALL_TEXT, palette::DARK_RED, Align::Left);
    list.text(last, 316.0, "Fast", SMALL_TEXT, palette::DARK_RED, Align::Right);
}"""),
("""/// The preview: the sample line written so far,""",
 """#[allow(dead_code)]
/// The preview: the sample line written so far,"""),
])
edit("crates/ssd-game/src/menu/text.rs", [
("""const SPEEDS: u8 = 5;""", """const SPEEDS: u8 = 6;"""),
])
edit("crates/ssd-game/src/menu/driver.rs", [
("""            Action::Choose(Entry::Text) => self.nav.open_text(probe.text_speed()),""",
 """            Action::Choose(Entry::Text) => {
                let speed = self.options.game.get(ssd_menus::options::gameplay::GAME_SPEED);
                let speed = speed.and_then(|speed| u8::try_from(speed).ok());
                self.nav.open_text(speed.unwrap_or(ssd_menus::options::gameplay::GAME_SPEED_DEFAULT));
            }"""),
("""        events.append(&mut self.cheat_events);
        if self.cheats_installed {""",
 """        events.append(&mut self.cheat_events);
        events.extend(self.speed_menu_sync(wram));
        if self.cheats_installed {"""),
("""    /// The HD Save screen's slots, as the cartridge `sram` has them now""",
 """    /// The original's Speed screen (Rush ROM, `fix_speedmenu.py`): `7F:F2F4` holds the game speed for the screen's
    /// cursor; a choice there comes back with bit 7 set and becomes the Game speed option. `7F:F2F5` is 1 while a plan
    /// presses behind the curtain: the ROM's effect queue drops the cursor's sounds of those presses.
    fn speed_menu_sync(&mut self, wram: &[u8]) -> Vec<HostEvent> {
        use ssd_menus::options::gameplay::{GAME_SPEED, GAME_SPEED_CHOICES, GAME_SPEED_DEFAULT};
        const BYTE: u32 = 0x7F_F2F4;
        const MUTE: u32 = 0x7F_F2F5;
        let mut events = Vec::new();
        let at = (BYTE - 0x7E_0000) as usize;
        let last = i64::try_from(GAME_SPEED_CHOICES.len()).unwrap_or(6) - 1;
        let current =
            self.options.game.get(GAME_SPEED).unwrap_or(i64::from(GAME_SPEED_DEFAULT)).clamp(0, last);
        if let Some(&byte) = wram.get(at) {
            // (only the ROM's own answer, 0x80 + a speed: the power-on fill of work RAM is not one)
            if (0x80..=0x80 + last).contains(&i64::from(byte)) {
                let chosen = i64::from(byte & 0x7F);
                self.options.game.set(GAME_SPEED, chosen);
                events.push(HostEvent::Wram { address: BYTE, bytes: vec![chosen as u8] });
            } else if i64::from(byte) != current {
                events.push(HostEvent::Wram { address: BYTE, bytes: vec![current as u8] });
            }
        }
        let mute = u8::from(self.running.as_ref().is_some_and(|running| {
            !(self.curtain == Curtain::Lifted && running.pace_when_lifted)
        }));
        if wram.get(at + 1).is_some_and(|&now| now != mute) {
            events.push(HostEvent::Wram { address: MUTE, bytes: vec![mute] });
        }
        events
    }

    /// The HD Save screen's slots, as the cartridge `sram` has them now"""),
])

# ---- zd：HD 選單幕後代按的幀（幕已拉起、計畫在跑）畫面不會顯示：PPU 不合成像素、不記錄繪圖紀錄，模擬快很多 ----
# 筆電紀錄：選單計畫的幀每幀約 6 ms（一般遊玩約 2.8 ms），8 ms 預算下一個視窗幀只跑得完 1～2 幀，開選單變慢。
edit("crates/ssd-app/src/app.rs", [
("""        let driven = Instant::now();
        let stopped = if n == 0 || every_sound {""",
 """        if state.hd.as_ref().is_some_and(|hd| hd.busy() && hd.driver().curtain() == Curtain::Up) {
            machine.set_compose_pixels(false);
            machine.set_line_log(false);
        }
        let driven = Instant::now();
        let stopped = if n == 0 || every_sound {"""),
])

# ---- ze：pacing 紀錄加上各階段（模擬、驅動、紀錄、HD）的平均時間，找出慢的地方 ----
edit("crates/ssd-app/src/app.rs", [
("""        pacing_note(cost.total, stages.frames(), present, waiting.elapsed(), frames_run);
    }""",
 """        pacing_note(cost.total, stages.frames(), present, waiting.elapsed(), frames_run);
        stage_note(&stages);
    }"""),
("""/// The pacing of the window, summed up in the log every 5 s""",
 """/// The stages of the window frames (`Stages`), averaged in the log every 5 s, beside the pacing.
fn stage_note(stages: &Stages) {
    use std::sync::Mutex;
    static ACC: Mutex<Option<(Instant, u32, [f64; 4])>> = Mutex::new(None);
    let Ok(mut guard) = ACC.lock() else { return };
    let acc = guard.get_or_insert_with(|| (Instant::now(), 0, [0.0; 4]));
    acc.1 += 1;
    for (index, part) in [stages.emulate, stages.driver, stages.history, stages.hd].iter().enumerate() {
        acc.2[index] += part.as_secs_f64() * 1000.0;
    }
    if acc.0.elapsed().as_secs_f64() >= 5.0 {
        let n = f64::from(acc.1.max(1));
        log::info!(
            "stages: a window frame: emulate {:.2}, driver {:.2}, history {:.2}, hd {:.2} ms",
            acc.2[0] / n,
            acc.2[1] / n,
            acc.2[2] / n,
            acc.2[3] / n
        );
        *acc = (Instant::now(), 0, [0.0; 4]);
    }
}

/// The pacing of the window, summed up in the log every 5 s"""),
])

# ---- zf：選單代按的連發（同一個視窗幀內的第 2 輪起）不送聲音（裝置佇列即時值＜40 ms 時例外）：聲音佇列不再越積越長（筆電紀錄：佇列 200 ms＝音樂延遲） ----
edit("crates/ssd-app/src/app.rs", [
("""        frames_run += run_frames(state, machine, session, symbols, pad, audio, frames)?;
        // (the frames of a menu's press, behind its curtain, run from where the first left off)""",
 """        // (only the first round's sound is heard: the rounds after it run ahead of the clock, and their sound would
        // pile up in the device's queue, the music falling behind the picture by as much)
        // (a round after the first is heard only while the sound the device holds now, with the samples of this window
        // frame, is about to run out (under LOW_MS): a queue merely short of its target is the normal state of a slow
        // machine, and hearing the rounds then plays the music behind the curtain fast, as the laptop's recording of the
        // field menu has it; a long window frame at a game speed still gets the sound of its time)
        // (a round not heard runs with the sound chip all but stopped, 1/256 of its clock: the music pauses behind the
        // curtain instead of jumping ahead by the frames not heard, seconds at a menu's press on the laptop's recording;
        // the chip still answers the game's ports, only slower; the little it plays is kept, not dropped: dropped, the
        // music skipped by as much, a tenth of a second at a field menu's press on this machine's own recording; at 1/64 the
        // kept sound of a 640-frame press, 170 ms, went past the queue's cap and was cut there)
        let heard = round == 0 || audio.live_ms() < LOW_MS;
        let sink: &mut dyn AudioSink = &mut *audio;
        let apu = machine.apu_clock_ratio();
        if !heard {
            machine.set_apu_clock_ratio(apu.0 as u32, (apu.1 * 256) as u32);
        }
        let ran = run_frames(state, machine, session, symbols, pad, sink, frames);
        if !heard {
            machine.set_apu_clock_ratio(apu.0 as u32, apu.1 as u32);
        }
        frames_run += ran?;
        // (the frames of a menu's press, behind its curtain, run from where the first left off)"""),
])
edit("crates/ssd-app/src/app.rs", [
("const HD_BURST: u32 = 64;", """const HD_BURST: u32 = 64;
/// The sound queue under which a burst's rounds after the first are heard (see [`HD_BURST`]): two frames of sound, the
/// queue about to run dry.
const LOW_MS: f32 = 40.0;"""),
])
edit("crates/ssd-app/src/audio.rs", [
("""    /// Sets the volume and the output the samples are shaped by from now on.""",
 """    /// The sound the device holds now and the samples of this window frame not yet sent, in milliseconds.
    pub(crate) fn live_ms(&self) -> f32 {
        let queued = self
            .playback
            .as_ref()
            .and_then(|playback| playback.stream.queued_bytes().ok())
            .map_or(0, |q| q.max(0) as usize);
        ms_of(queued + self.pending.len() * 4)
    }

    /// Sets the volume and the output the samples are shaped by from now on."""),
])

# ---- zg：慢視窗幀的門檻 100 ms → 33 ms（兩個 60 Hz 畫格）：筆電的頓挫是 40～60 ms 的單幀，紀錄要寫出它們的分項 ----
edit("crates/ssd-app/src/app.rs", [
("const SLOW_FRAME: Duration = Duration::from_millis(100);", "const SLOW_FRAME: Duration = Duration::from_millis(33);"),
("""        assert_eq!(slow_frame_line(&slow_cost(50)), None, "50 ms is not slow");
        assert_eq!(slow_frame_line(&slow_cost(100)), None, "100 ms is not slow either");""",
 """        assert_eq!(slow_frame_line(&slow_cost(20)), None, "20 ms is not slow");
        assert_eq!(slow_frame_line(&slow_cost(33)), None, "33 ms is not slow either");"""),
])

# ---- zi：遊戲速度（tempo）下，一個視窗幀補跑的遊戲幀以約 10 ms 為上限（原本最多 8 幀＝3 倍速時 45 ms 的單幀頓挫，
# 而且越補越慢）；追不上的時間由 wait 的「落後 5 個畫格就重來」放掉 ----
edit("crates/ssd-app/src/app.rs", [
("""            return (1 + owed as u32).min(CATCH_UP);
        }""",
 """            // (at a game speed a window frame catches up no more than TEMPO_CATCH_TIME of frames: eight of them were a
            // 45 ms window frame at 3 times, the next one owing more still; what is not caught up is dropped by `wait`)
            // (never under the speed's frames of a refresh and one more, or a 60 Hz screen never reaches the speed)
            let cap = if let Some((frames, refreshes)) = self.tempo {
                let fits = (TEMPO_CATCH_TIME.as_secs_f64() / self.cost.as_secs_f64().max(1e-5)) as u32;
                fits.max(frames.div_ceil(refreshes.max(1)) + 1).clamp(1, CATCH_UP)
            } else {
                CATCH_UP
            };
            return (1 + owed as u32).min(cap);
        }"""),
("""const CATCH_UP: u32 = 8;""",
 """const CATCH_UP: u32 = 8;
/// The most time of frames a window frame runs to catch up at a game speed (see [`CATCH_UP`]).
const TEMPO_CATCH_TIME: Duration = Duration::from_millis(10);"""),
])

# ---- zj：戰鬥「選單／能力」頁的基紐頭像（精靈畫的整張臉，鍵 0x695459FEDB6CECFD）：美術包把它畫成金髮臉，
#          上游整個剔除而退回像素圖；改成比照內爾，取美術包中基紐自己的頭像 face-B350-1 ----
edit("crates/ssd-hd/src/art_index.rs", [
("""    ("battle-zarbon-801", 0xB7D6_B360_FC00_302F),
    ("fgfx-695459fedb", 0x6954_59FE_DB6C_ECFD),
""", """    ("battle-zarbon-801", 0xB7D6_B360_FC00_302F),
"""),
("""    ("face-8E09-0", None, "face-8E09-1"),
];""", """    ("face-8E09-0", None, "face-8E09-1"),
    // Captain Ginyu's whole face as sprites (the party's Ginyu on the battle's status page, the Ginyu squad's scene):
    // the pack's art of it is a blond face; `face-B350-1` is the pack's picture of Ginyu's face
    ("fgfx-695459fedb", Some(0x6954_59FE_DB6C_ECFD), "face-B350-1"),
];"""),
("""        assert_eq!(fixed.objects_with(0x6954_59FE_DB6C_ECFD), &[] as &[u32], "the whole face");""",
 """        assert_eq!(fixed.objects_with(0x6954_59FE_DB6C_ECFD).len(), 1, "the whole face stays (art of face-B350-1)");"""),
("""        assert_eq!(fixed.objects_with(0x499A_647E_4B80_548D).len(), 1, "Goku's face as it was");
        assert_eq!(fixed.objects().len(), 3);""",
 """        assert_eq!(fixed.objects_with(0x499A_647E_4B80_548D).len(), 1, "Goku's face as it was");
        assert_eq!(fixed.objects().len(), 4);"""),
])

# ---- zk：圖塊歸屬同分時優先頭像資產：基紐臉的圖塊同時在頭像 16:B350 與精靈圖組中、連續長度相同，
#          上游取先列者（精靈圖組，無頭像美術）→ 戰鬥「能力」頁退回像素圖 ----
edit("crates/ssd-hd/src/binding.rs", [
("""                    if run >= 2 && best.is_none_or(|(longest, _)| run > longest) {""",
 """                    // (a tie goes to a portrait's asset: a face whose characters are also a sheet of sprites, Captain
                    // Ginyu's, is drawn from the art of its picture on the battle's status page)
                    let portrait = |c: &TileRef| index.asset(c.asset).id.starts_with("portrait/");
                    if run >= 2
                        && best.is_none_or(|(longest, held)| {
                            run > longest || (run == longest && portrait(&candidate) && !portrait(&held))
                        })
                    {"""),
])

# ---- zl：診斷（SSD_ART_DIAG）：頭像圖塊綁到哪個資產、索引裡有哪些候選（只在設了環境變數時輸出） ----
edit("crates/ssd-hd/src/binding.rs", [
("""    /// A number that changes whenever the binding does.""",
 """    /// (diagnostics, `SSD_ART_DIAG`) The pack tiles that hold the 4-bit character at the VRAM word `address`, as
    /// (asset id, tile).
    pub(crate) fn diag_candidates(&self, address: u16) -> Vec<(String, u32)> {
        let Some(vram) = self.vram.as_deref() else { return Vec::new() };
        let at = usize::from(address) / 16 * 16;
        let Some(chars) = vram.get(at..at + 16) else { return Vec::new() };
        if chars.iter().all(|&word| word == 0) {
            return Vec::new();
        }
        let index = self.index.get();
        index
            .candidates(4, word_key(chars))
            .iter()
            .map(|candidate| (index.asset(candidate.asset).id.clone(), candidate.tile))
            .collect()
    }

    /// A number that changes whenever the binding does."""),
])
edit("crates/ssd-hd/src/art.rs", [
("""        let Some(tile) = binder.tile(4, char) else { return (Choice::None, false) };
        let candidates = &self.asset_pictures[tile.asset as usize];""",
 """        static DIAG: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
        if *DIAG.get_or_init(|| std::env::var_os("SSD_ART_DIAG").is_some()) {
            static SEEN: std::sync::Mutex<Vec<(u16, u8, bool)>> = std::sync::Mutex::new(Vec::new());
            let found = binder.diag_candidates(char);
            let bound = binder.tile(4, char).map(|tile| {
                (
                    self.pack.index.asset(tile.asset).id.clone(),
                    tile.tile,
                    self.asset_pictures[tile.asset as usize].len(),
                )
            });
            let faces = found.iter().any(|(id, _)| id.starts_with("portrait/"))
                || bound.as_ref().is_some_and(|(id, _, _)| id.starts_with("portrait/"));
            if faces
                && let Ok(mut seen) = SEEN.lock()
                && seen.len() < 4096
                && !seen.contains(&(char, palette, object))
            {
                seen.push((char, palette, object));
                eprintln!("ARTDIAG char {char:04X} palette {palette} object {object}: bound {bound:?} candidates {found:?}");
            }
        }
        let Some(tile) = binder.tile(4, char) else { return (Choice::None, false) };
        let candidates = &self.asset_pictures[tile.asset as usize];"""),
])

# ---- zm：養成版（T60 系）在狀態頁載入基紐／弗力札頭像時換成「重新對應色號」的圖塊（Rush 版 24:8C00 基紐、
#          24:8000／24:8400 弗力札），美術包認不得 → 地圖與戰鬥中的「能力」頁退回像素圖。開美術包時把這些圖塊
#          登記成原頭像資產的別名（同一組圖、同一張 HD 畫）。只在 ROM 有那段換圖程式（24:8800）時才做 ----
edit("crates/ssd-hd/src/pack.rs", [
("""/// Where the pack lists its own pose variants.""",
 """/// The faces a hack of the game loads with their colour indices remapped (the status pages share two palette rows): the
/// 32 tiles of the remapped set (a LoROM bus address) and the asset of the original set, whose pictures they show.
const REMAPPED_FACES: &[(u32, &str)] = &[
    (0x24_8C00, "portrait/16:B350/4bpp"),
    (0x24_8000, "portrait/16:B727/4bpp"),
    (0x24_8400, "portrait/16:BB4F/4bpp"),
];
/// The start of the hack's loader that copies those sets (`24:8800`: REP #$30, LDA $12, CMP #$0031).
const REMAP_LOADER: (u32, &[u8]) = (0x24_8800, &[0xC2, 0x30, 0xA5, 0x12, 0xC9, 0x31, 0x00]);

impl Pack {
    /// The pack with the remapped sets of [`REMAPPED_FACES`] bound to the pictures of their original sets, when `rom` has
    /// the hack's loader ([`REMAP_LOADER`]); as it was otherwise.
    #[must_use]
    pub fn with_remapped_faces(mut self, rom: &[u8]) -> Self {
        let offset = |bus: u32| (((bus >> 16) & 0x7F) as usize) * 0x8000 + (bus as usize & 0x7FFF);
        let (loader, code) = REMAP_LOADER;
        if rom.get(offset(loader)..offset(loader) + code.len()) != Some(code) {
            return self;
        }
        let mut assets = self.index.assets().to_vec();
        let mut pictures = self.art.pictures().to_vec();
        let mut added = Vec::new();
        for &(bus, original) in REMAPPED_FACES {
            let Some(bytes) = rom.get(offset(bus)..offset(bus) + 0x400) else { continue };
            let Some(source) = assets.iter().find(|asset| asset.id == original).cloned() else { continue };
            let id = format!("portrait/{:02X}:{:04X}/4bpp", bus >> 16, bus & 0xFFFF);
            let shown: Vec<_> = pictures
                .iter()
                .filter(|picture| picture.asset == original)
                .map(|picture| crate::art_index::Picture { asset: id.clone(), ..picture.clone() })
                .collect();
            if shown.is_empty() {
                continue;
            }
            let keys = bytes
                .chunks_exact(32)
                .map(|tile| {
                    let words: Vec<u16> =
                        tile.chunks_exact(2).map(|word| u16::from_le_bytes([word[0], word[1]])).collect();
                    word_key(&words)
                })
                .collect();
            pictures.extend(shown);
            assets.push(Asset { id: id.clone(), keys, ..source });
            added.push(id);
        }
        if !added.is_empty() {
            log::info!("HD art: the remapped faces {} take the pictures of their sets", added.join(", "));
            self.index = Index::new(assets);
            self.art = crate::art_index::ArtIndex::new(pictures, self.art.objects().to_vec());
        }
        self
    }
}

/// Where the pack lists its own pose variants."""),
])
edit("crates/ssd-app/src/hd_art.rs", [
("""                .with_art_override(&overrides)
        });""",
 """                .with_art_override(&overrides)
                .with_remapped_faces(rom)
        });"""),
])

# ---- zn：遊戲速度跟不上時（筆電 3 倍只跑到 2.3 倍），聲音晶片時脈依「實際達到的速度」調整：
#          原本固定 1/3 → 每秒只產出 77% 聲音，其餘聽成斷音（筆電紀錄每 5 秒 90～118 次） ----
edit("crates/ssd-app/src/app.rs", [
("""        set_battle_tempo(&mut state, machine, &mut pacer, tempo);
        let mut frames_run = 0_u32;
        let mut requested = 0_u32;""",
 """        set_battle_tempo(&mut state, machine, &mut pacer, tempo);
        // (at a game speed the machine cannot keep, the sound chip runs at the speed reached, not the one asked: 1/3 of
        // its clock at 3x on a machine that reaches 2.3x made 77% of the sound, the rest heard as gaps)
        let tempo_asked = tempo.map(|(frames, refreshes)| f64::from(frames) / f64::from(refreshes.max(1)));
        if let Some(asked) = tempo_asked.filter(|&asked| asked > 1.0) {
            let reached = tempo_reached(None, asked);
            // (not while the queue holds over 150 ms, 30 past its target: the sound made faster than the time then catches up)
            if reached < asked - 0.1 && audio.health().0 < 150.0 {
                // (with the queue under 60 ms the chip makes 8% more, to fill it again before a long window frame)
                let fill = if audio.health().0 < 60.0 { 0.92 } else { 1.0 };
                let speed = ((reached * fill).max(1.0) * 20.0).round() / 20.0;
                machine.set_apu_clock_ratio(1000, (speed * 1000.0) as u32);
            }
        } else {
            tempo_reached(None, 0.0);
        }
        let mut frames_run = 0_u32;
        let mut requested = 0_u32;"""),
("""            pacer.note_cost(frames_run, state.stages.frames());""",
 """            pacer.note_cost(frames_run, state.stages.frames());
            if let Some(asked) = tempo_asked.filter(|&asked| asked > 1.0) {
                tempo_reached(Some((requested, pacer.frame_time)), asked);
            }"""),
("""/// Sets the window frame's battle speed ([`battle_tempo_now`])""",
 """/// The game speed reached lately, in speeds of the game (3.0 at 3x), smoothed over about 10 window frames; `asked` when
/// nothing was noted since the speed was set. `noted`: the frames of the game a window frame heard and one display
/// refresh, noted at the end of the window frame. `asked` 0 forgets what was reached (no game speed now).
fn tempo_reached(noted: Option<(u32, Duration)>, asked: f64) -> f64 {
    static REACHED: std::sync::Mutex<(Option<Instant>, f64)> = std::sync::Mutex::new((None, 0.0));
    let Ok(mut reached) = REACHED.lock() else { return asked };
    if asked <= 0.0 {
        *reached = (None, 0.0);
        return asked;
    }
    match noted {
        None => {
            if reached.0.is_none() {
                reached.1 = asked;
            }
        }
        Some((frames, refresh)) => {
            let now = Instant::now();
            if let Some(last) = reached.0 {
                let wall = now.duration_since(last).as_secs_f64();
                if wall > 0.0 && wall < 0.25 {
                    let speed = (f64::from(frames) * refresh.as_secs_f64() / wall).min(asked);
                    reached.1 = reached.1 * 0.9 + speed * 0.1;
                }
            } else {
                reached.1 = asked;
            }
            reached.0 = Some(now);
        }
    }
    reached.1
}

/// Sets the window frame's battle speed ([`battle_tempo_now`])"""),
])

# ---- zo：選單按鍵在幕後跑的那幾格（HD 選單忙碌或簾幕未落下），HD 畫面被拒絕時保留上一張 HD 畫面：
# 原本會退回 PPU 的 256×224 原始畫面，視窗裡變成置中的小框約 1 秒（使用者 PC 錄影：開關戰鬥卡、能力、卡片時）。
# 診斷（SSD_VIEW_LOG）：記下被拒絕的那格是保留還是退回、原因。
edit("crates/ssd-app/src/app.rs", [
("""    let Some(hd) = state.hd.as_mut() else { return };
    hd.prepare_view(machine.wram(), state.video.narrow);""",
 """    let Some(hd) = state.hd.as_mut() else { return };
    // An HD menu at work (a press under way, or its curtain not down): the window shows the menu over the picture it
    // keeps, so a frame the Enhanced picture refuses keeps the last picture rather than the PPU's 256-wide frame
    let menu_held = hd.busy() || hd.driver().curtain() != Curtain::Down;
    hd.prepare_view(machine.wram(), state.video.narrow);"""),
("""        if matches!(draw, Draw::Again | Draw::Later | Draw::Next) && view.is_none() {
            if matches!(draw, Draw::Later | Draw::Next) || state.held_picture {""",
 """        if view.is_none() && (matches!(draw, Draw::Again | Draw::Later | Draw::Next) || menu_held) {
            let keep = matches!(draw, Draw::Later | Draw::Next) || state.held_picture || menu_held;
            if ssd_hd::world::view_log_on() {
                ssd_hd::world::view_log(
                    "refused",
                    &format!(
                        "{draw:?} keep {keep} (held {}, menu {menu_held}, log {:?}, has picture {})",
                        state.held_picture,
                        machine.frame_log().map(|log| log.complete),
                        state.hd_view.is_some()
                    ),
                );
            }
            if keep {"""),
])

# ---- zp：幕後代按的音效靜音（7F:F2F5）只在簾幕沒拉起時：舞空術／降落／使用等「拉起簾幕、原版動畫可見」的流程，
# 原本整段都靜音 → 降落時停止風聲的音效被 ROM 丟掉，風聲在降落後一直響（使用者 PC 錄影；bd9a389 起）。
edit("crates/ssd-game/src/menu/driver.rs", [
("""        let mute = u8::from(self.running.as_ref().is_some_and(|running| {
            !(self.curtain == Curtain::Lifted && running.pace_when_lifted)
        }));""",
 """        // (a plan that lifted the curtain shows the original's own animation, Fly and Land among them: its sounds are
        // heard, or the effect that ends one, the wind of Fly at its landing, is dropped and the wind plays on)
        let mute = u8::from(self.running.is_some() && self.curtain != Curtain::Lifted);"""),
])

# ---- zq：頭像表沒登記的角色（T60 的茲姆利 23、邁馬 24、卡魯科 54 等），改讀隊伍記錄第 2 個位元組（原版地圖角落的讀法）。
# 使用者回報：第八人以後地圖角落與能力頁頭像全黑（CHARACTER_FACES 這幾格是 None）。
edit("crates/ssd-game/src/menu.rs", [
("""        self.labels.characters.get(usize::from(character)).and_then(|label| label.face)
    }""",
 """        // (a character the catalogue knows no face for, Tsumuri, Maima and T60's newcomers among them, has the face the
        // original's corner draws: the unit byte of its party record)
        self.labels
            .characters
            .get(usize::from(character))
            .and_then(|label| label.face)
            .or_else(|| self.record_of(character).and_then(|record| self.byte(record + RECORD_UNIT)))
    }"""),
("""        let mut labels = self.labels.clone();
        if let Some(label) = labels.characters.get_mut(usize::from(T60_FRIEZA)) {
            label.face = self.face_of(T60_FRIEZA);
        }
        labels""",
 """        let mut labels = self.labels.clone();
        for (index, label) in labels.characters.iter_mut().enumerate() {
            if let Ok(character) = u8::try_from(index)
                && (character == T60_FRIEZA || label.face.is_none())
            {
                label.face = self.face_of(character);
            }
        }
        labels"""),
])

# ---- zr：角落頭像的調色盤照原版查 02:A284（頭像編號 × 2 → 09 bank 的調色盤；01:C79F），不再只認寫死的幾個：
# 茲姆利 23、邁馬 24、卡魯科 54、丹丹 61 是 09:D220（納美克綠），原本都被畫成 09:D200 的人類膚色。
edit("crates/ssd-catalogue/src/art.rs", [
("""    let palette = match face {
        0x35..=0x38 => 0x09_D300,
        0x31 => 0x09_E300,
        _ => rom.pointer(d::OBJECT_PORTRAIT_PALETTES + 2 * u32::from(palette_object), PALETTE_BANK)?,
    };""",
 """    // (the original's corner reads the palette of a face from the words at 02:A284, one per face index, in bank 09
    // (01:C79F): the Namekians' faces have Piccolo's, Frieza's forms and Ginyu theirs)
    let palette = match rom.pointer(FACE_PALETTES + 2 * u32::from(face), PALETTE_BANK) {
        Ok(palette) if (0x09_8000..0x0A_0000).contains(&palette) => palette,
        _ => match face {
            0x35..=0x38 => 0x09_D300,
            0x31 => 0x09_E300,
            _ => rom.pointer(d::OBJECT_PORTRAIT_PALETTES + 2 * u32::from(palette_object), PALETTE_BANK)?,
        },
    };"""),
("""const PICTURE_ENTRY: u32 = 3;""",
 """const PICTURE_ENTRY: u32 = 3;
/// The palette of each face of the corner: a word per face index, an address in bank 09 (`01:C79F`).
const FACE_PALETTES: u32 = 0x02_A284;"""),
])

# ---- zs：角落頭像用頭像組的前半或後半，照原版查 02:A57C 的位元表（01:CA13，第 face/8 個位元組的 1<<(face&7) 位元），
# 不再只認寫死的幾個：茲姆利 23、卡魯科 54 是後半（原版畫面對照：23 與 24 同一張臉、54 是橘底那張）。
edit("crates/ssd-catalogue/src/art.rs", [
("""    let half = u8::from(SECOND_FACE_PICTURES.contains(&face));
    let cells = if half == 0 { &PICTURE } else { &SECOND_PICTURE };
    picture(rom, &set, ("face_portrait_pointers", face), palette, cells, half)""",
 """    // (the original's corner takes the half from the bits at 02:A57C, one per face index (01:CA13))
    let half = match rom.u8(FACE_HALVES + u32::from(face / 8)) {
        Ok(byte) => (byte >> (face % 8)) & 1,
        Err(_) => u8::from(SECOND_FACE_PICTURES.contains(&face)),
    };
    let cells = if half == 0 { &PICTURE } else { &SECOND_PICTURE };
    picture(rom, &set, ("face_portrait_pointers", face), palette, cells, half)"""),
("""const FACE_PALETTES: u32 = 0x02_A284;""",
 """const FACE_PALETTES: u32 = 0x02_A284;
/// Which half of its set each face of the corner shows: a bit per face index (`01:CA13`).
const FACE_HALVES: u32 = 0x02_A57C;"""),
])

# ---- zt：存檔／讀檔畫面各欄的頭像依存檔裡的隊伍記錄：弗力札（13）照記錄第 2 個位元組換型態臉（0x35–0x38），
# 頭像表沒登記的角色同樣讀那個位元組（與 zq 的地圖角落一致）。直接讀存檔映像（$7E:2800 起每人 32 位元組），
# 因為 Slot::record 只收 0–11 號，T60 的弗力札是 13 號。使用者要求所有頭像處都要隨型態，實機查到只有存檔欄沒換。
edit("crates/ssd-game/src/menu/save.rs", [
("""    let faces = party
        .iter()
        .map(|&id| labels.characters.get(usize::from(id)).and_then(|label| label.face))
        .collect();
    let level = party
        .first()
        .and_then(|&leader| slot.record(leader).ok().map(|r| (leader, r)))""",
 """    // (Frieza's face follows the form his record holds, and a character the catalogue knows no face for has the
    // unit byte of its record, as the corner and the menus show them now)
    let faces = party
        .iter()
        .map(|&id| {
            let unit = slot.image().get(usize::from(id) * 32 + 1).copied();
            match (id, unit) {
                (13, Some(unit @ 0x35..=0x38)) => Some(unit),
                _ => labels.characters.get(usize::from(id)).and_then(|label| label.face).or(unit),
            }
        })
        .collect();
    let level = party
        .first()
        .and_then(|&leader| slot.record(leader).ok().map(|r| (leader, r)))"""),
])
edit("crates/ssd-menus/src/saveedit.rs", [
("""        let faces = party
            .iter()
            .map(|&id| self.labels.characters.get(usize::from(id)).and_then(|label| label.face))
            .collect();""",
 """        // (Frieza's face follows the form his record holds; a character with no face in the catalogue has its unit)
        let faces = party
            .iter()
            .map(|&id| {
                let unit = slot.image().get(usize::from(id) * 32 + 1).copied();
                match (id, unit) {
                    (13, Some(unit @ 0x35..=0x38)) => Some(unit),
                    _ => self.labels.characters.get(usize::from(id)).and_then(|label| label.face).or(unit),
                }
            })
            .collect();"""),
])

# ---- zu：一整塊填滿外框的深色單色長方形不是地面影子（2026-12-14 使用者錄影：大猿悟飯閃避後頭頸處的暗色方塊）。
# 大猿閃避姿勢的頭（色盤 6，特效類）有兩塊並排的 16×16 純深棕頭髮圖塊（圖塊 0x22），合起來 32×16、寬是高的 2 倍、
# 每列一段且位於頭部外框下半 → blob() 與 below() 都成立，被當成「碰到閃光的地面影子」從頭部美術裡挖掉、改畫成半透明暗色，
# 露出後面的背景。真正的影子（橢圓、兩人相疊的波浪形、被打彎的影子）都不會剛好填滿整個外框；受擊姿勢同色圖塊是 L 形，本來就不受影響。----
edit("crates/ssd-hd/src/art/poses.rs", [
("""    if 100 * opaque < 40 * w * h {
        return false;
    }
    arr.chunks(w).all(|row| {""",
 """    if 100 * opaque < 40 * w * h {
        return false;
    }
    // A dark block that fills its whole box is a flat part of a figure (the great ape's hair when he dodges: two
    // 16x16 pieces side by side), never a shadow, which is rounded at its ends
    if opaque == w * h {
        return false;
    }
    arr.chunks(w).all(|row| {"""),
("""        assert!(!blob(&[2_u8; 4 * 8], 4, 8));""",
 """        assert!(!blob(&[2_u8; 4 * 8], 4, 8));
        // A wide block that fills its box (two flat dark pieces of hair side by side) is not one either
        assert!(!blob(&[2_u8; 32 * 16], 32, 16));"""),
])

# ---- zv：存檔編輯器列出 T60 的弗力札（13）與基紐（14）（2026-12-14 使用者要求）。
# 存檔映像（$7E:2800 起）每個角色 32 位元組、依角色 id 排列；T60 的 12–14 號角色記錄就在 id×32（遊戲自己讀 $29DB＝基紐 +1B），
# 映像有 0x3F0 位元組，放得下 15 筆。Slot::record 原本只收 0–11，編輯器取不到 13、14 的記錄就整個略過。
# 擴充等級（level_cap 資料包）在狀態裡只有 12 格：13、14 借 8、9 的格子（同 ssd-game 的 level_slot），編輯器照這個對應讀寫。----
edit("crates/ssd-save/src/slot.rs", [
("""/// Characters the roster has room for (character ids 0 to 11).
pub const ROSTER_LEN: usize = 12;""",
 """/// Characters the roster has room for (character ids 0 to 14): the original's twelve, and T60's 12, Frieza (13) and Ginyu
/// (14), whose records the game keeps at the same place (id x 32 of the image, which has room for them).
pub const ROSTER_LEN: usize = 15;"""),
("""        assert!(slot.set_record(12, &record).is_err());
        assert!(slot.record(12).is_err());""",
 """        assert!(slot.set_record(15, &record).is_err());
        assert!(slot.record(15).is_err());"""),
])
edit("crates/ssd-menus/src/saveedit.rs", [
("""            let levels = state.levels.get_or_insert_with(|| vec![0; LEVEL_BYTES]);
            let (at, exp_at) = (2 * usize::from(edit.id), 2 * 12 + usize::from(edit.id));""",
 """            let Some(slot) = wide_slot(edit.id) else { continue };
            let levels = state.levels.get_or_insert_with(|| vec![0; LEVEL_BYTES]);
            let (at, exp_at) = (2 * usize::from(slot), 2 * 12 + usize::from(slot));"""),
("""        let (level, exp_high) = match state.levels.as_deref() {
            Some(levels) if id < 12 => (
                pair(levels, 2 * usize::from(id)),
                levels.get(24 + usize::from(id)).copied().unwrap_or(0),
            ),
            _ => (0, 0),
        };""",
 """        let (level, exp_high) = match (state.levels.as_deref(), wide_slot(id)) {
            (Some(levels), Some(slot)) => (
                pair(levels, 2 * usize::from(slot)),
                levels.get(24 + usize::from(slot)).copied().unwrap_or(0),
            ),
            _ => (0, 0),
        };"""),
("""/// The BP a member has over the table's value for its level""",
 """/// The slot of character `id` in the mod state's twelve wide levels: T60's Frieza (13) and Ginyu (14) take those of 8 and 9,
/// who have no level table (as ssd-game's `level_slot`); no slot past them.
#[must_use]
pub fn wide_slot(id: u8) -> Option<u8> {
    match id {
        13 => Some(8),
        14 => Some(9),
        8 | 9 => None,
        id if id < 12 => Some(id),
        _ => None,
    }
}

/// The BP a member has over the table's value for its level"""),
])

# ---- 作弊選單「Z 卡給誰」列出 T60 的 12–14 號角色（弗力札 13、基紐 14）（2026-12-14 使用者要求）----
# 戰鬥端（ssd-game cheats.rs fighter_wrapper）只比對出手者記錄 +1C 的角色編號，不限 12 以內；名稱取自已擴為 15 人的目錄。
edit("crates/ssd-menus/src/cheats.rs", [
("/// The number of characters a Z card can be for (the party's twelve, character ids 0 to 11).\npub const CHARACTERS: u8 = 12;",
 "/// The number of characters a Z card can be for (character ids 0 to 14: the party's twelve, then T60's 12, Frieza 13, Ginyu 14).\npub const CHARACTERS: u8 = 15;"),
])

# ---- 存檔編輯器與養成版相容（2026-12-14 使用者要求測試相容性後恢復編輯器）----
# 1. 道具狀態字 item_extra：養成版由 7E:2BA0 搬到 7E:2C80（影像 +$480，見第四輪），影像 +$3A0 起是養成版自己的資料；
#    編輯器寫回時若照原版位置寫 +$3A0，會打亂那 48 位元組（實測確認）。
edit("crates/ssd-save/src/slot.rs", [
("const ITEM_WORDS: usize = 0x3A0;", "const ITEM_WORDS: usize = 0x480;"),
])
# 2. 自由成長資料包延伸等級：遊戲端（mods/levels.rs has_level_slot）延伸 0–7 號與弗力札 13、基紐 14；編輯器與狀態頁原本只認 0–7。
edit("crates/ssd-menus/src/saveedit.rs", [
("        self.level_cap.is_some()\n            && id < EXTENDED_IDS\n",
 "        self.level_cap.is_some()\n            && (id < EXTENDED_IDS || id == 13 || id == 14)\n"),
])
edit("crates/ssd-game/src/menu/status.rs", [
("        if character >= EXTENDED_IDS || level >= cap {",
 "        if !(character < EXTENDED_IDS || character == 13 || character == 14) || level >= cap {"),
])
# 3. 隊伍人數上限：養成版 12 人（標頭原寫死 /9）。
edit("crates/ssd-menus/src/saveedit/draw.rs", [
('    let count = format!("{in_party}/9");', '    let count = format!("{in_party}/12");'),
])

# 4. 標題畫面提示框：原位置（x 500、y 650）會蓋住養成版標題的「BY SIRYOINK」；改放右下角（畫布 1280×720），
#    避開「BY SIRYOINK」（x 446–744）與「CONTINUE」（底 y 649），框高 42 仍在畫布底邊 720 之內。
edit("crates/ssd-menus/src/saveedit/draw.rs", [
("    let rect = Rect::new(500.0, 650.0, 280.0, 46.0);", "    let rect = Rect::new(780.0, 672.0, 280.0, 42.0);"),
])

# 5. 第十位隊員（隊伍第 9 格）的 BP 高位：遊戲端存在 +0x32（借用 id 9 快照的位置，見第十六輪 SLOT_9_HIGH），
#    編輯器原照上游以 +2×位置 讀寫，第 9 格會讀寫到 +0x12（敵方第 0 筆的高位），超過 16,777,215 的 BP 會讀錯、寫丟。
#    第 10、11 格遊戲端沒有高位，比照不在隊伍中的角色，BP 上限為紀錄的 24 位元。
edit("crates/ssd-menus/src/saveedit.rs", [
("/// The BP a member has over the table's value for its level",
 "/// T60: where the mod state keeps the BP's high part of party position `position`: `+2p` for the first nine, `+0x32` for the\n"
 "/// tenth (the bytes of character 9's snapshot, as the game keeps it), none past the tenth.\n"
 "#[must_use]\npub fn party_high_at(position: usize) -> Option<usize> {\n"
 "    match position {\n        0..=8 => Some(2 * position),\n        9 => Some(0x32),\n        _ => None,\n    }\n}\n\n"
 "/// The BP a member has over the table's value for its level"),
("            .and_then(|position| state.high.as_deref().map(|high| pair(high, 2 * position)))",
 "            .and_then(party_high_at)\n            .and_then(|at| state.high.as_deref().map(|high| pair(high, at)))"),
("                for at in position\n                    .map(|position| 2 * position)",
 "                for at in position\n                    .and_then(party_high_at)"),
("            if let Some(position) = edit.position {\n                let high = state.high.get_or_insert_with(|| vec![0; HIGH_BYTES]);\n                if let Some(part) = high.get_mut(2 * position..2 * position + 2) {",
 "            if let Some(at) = edit.position.and_then(party_high_at) {\n                let high = state.high.get_or_insert_with(|| vec![0; HIGH_BYTES]);\n                if let Some(part) = high.get_mut(at..at + 2) {"),
("        if member.in_party() { self.bp_max() } else { self.bp_max().min(BENCHED_BP_MAX) }",
 "        if member.position.and_then(party_high_at).is_some() {\n            self.bp_max()\n        } else {\n            self.bp_max().min(BENCHED_BP_MAX)\n        }"),
])

# 6. 弗力札（13）、基紐（14）的 BP／HP／KI 由 T60 自己的表決定：每場戰鬥結束 23:8C00 依等級（最多 48）把三者設回表值，
#    超過 48 級時由自由成長的 t60_bp_restore 設成延伸曲線值。編輯器原本保留「原值與表值的差」（BP、KI），
#    實測基紐 L50 編輯器寫 KI 323、打完一場被遊戲改成 623。兩人改為完全照表：升降等級不帶差值，BP、KI 不能單獨調整。
edit("crates/ssd-menus/src/saveedit.rs", [
("/// The BP a member has over the table's value for its level",
 "/// T60: Frieza (13) and Ginyu (14), whose BP, HP and KI the game sets from their tables at the end of every fight.\n"
 "#[must_use]\npub fn table_bound(id: u8) -> bool {\n    id == 13 || id == 14\n}\n\n"
 "/// The BP a member has over the table's value for its level"),
("        let delta = delta_wide(growth, extended, member.level(), member.bp());\n        let ki = ki_delta(growth, extended, member.level(), member.record.max_ki());",
 "        let (delta, ki) = if table_bound(member.id) {\n            (0, 0)\n        } else {\n            (\n                delta_wide(growth, extended, member.level(), member.bp()),\n                ki_delta(growth, extended, member.level(), member.record.max_ki()),\n            )\n        };"),
("    fn change_bp(&mut self, by: i64) {\n        let Some(session) = self.session.as_ref() else { return };",
 "    fn change_bp(&mut self, by: i64) {\n        let Some(session) = self.session.as_ref() else { return };\n        if let Some(member) = session.members.get(session.member)\n            && table_bound(member.id)\n        {\n            let name = member.name.clone();\n            self.say(format!(\"{name}: BP and KI follow the level.\"));\n            return;\n        }"),
("    fn change_ki(&mut self, by: i64) {\n        let Some(session) = self.session.as_ref() else { return };\n        let Some(member) = session.members.get(session.member) else { return };",
 "    fn change_ki(&mut self, by: i64) {\n        let Some(session) = self.session.as_ref() else { return };\n        let Some(member) = session.members.get(session.member) else { return };\n        if table_bound(member.id) {\n            let name = member.name.clone();\n            self.say(format!(\"{name}: BP and KI follow the level.\"));\n            return;\n        }"),
])
for tsv, text in (("translations/zh-tw/ui-zh-tw.tsv", "{}的 ＢＰ 與 ＫＩ 由等級決定。"), ("translations/zh-hk/ui-zh-hk.tsv", "{}的 ＢＰ 與 ＫＩ 由等級決定。")):
    p_ = root / tsv
    t_ = p_.read_text(encoding="utf-8")
    line = "{}: BP and KI follow the level.\t" + text + "\n"
    if line not in t_:
        p_.write_text(t_.rstrip("\n") + "\n" + line, encoding="utf-8", newline="")

# 7. 舊版養成版 ROM 讓弗力札加入時，經驗值寫成悟空第 48 列（超賽亞人列）的 3,370,000（目前 ROM 新遊戲是 L1、0）。
#    RetroArch 卡在 48 級看不出來；Rush 開自由成長後這 337 萬被當成延伸曲線上的經驗，一場戰鬥就跳到 148 級。
#    升級檢查時，弗力札／基紐在原上限 48 級、經驗值 ≥ 3,370,000：扣掉這段多出來的（3,370,000 − 48 級起點），
#    之後在 48 級累積的經驗保留。Rush 自己的升級檢查每場都會跑，正常遊玩不會停在 48 級卻有這麼多經驗。
edit(LEVELS, [
("""fn level_up_record(ctx: &mut Ctx<'_>, record: u32, id: u8, cap: u16) {
    let mut level = effective_level(ctx, record);
""",
"""fn level_up_record(ctx: &mut Ctx<'_>, record: u32, id: u8, cap: u16) {
    let mut level = effective_level(ctx, record);
    if (id == T60_FRIEZA || id == T60_GINYU) && level == u16::from(game_cap(ctx, id)) {
        let exp = exp_of(ctx, record, id);
        let start = row_at(ctx, id, level).exp_start;
        if exp >= OLD_JOIN_EXP && start < OLD_JOIN_EXP {
            set_exp(ctx, record, id, exp - (OLD_JOIN_EXP - start));
        }
    }
"""),
("const T60_FRIEZA_ROWS: u32 = 0x23_8400;",
 "const T60_FRIEZA_ROWS: u32 = 0x23_8400;\n/// The EXP older T60 builds gave Frieza when he joined (Goku's 48th row, the Super Saiyan's).\nconst OLD_JOIN_EXP: u64 = 3_370_000;"),
])

# ---- 2026-12-14：太空船重力修行 +2 級給悟空本人（ROM fix_trials_goku_record.py 的 Rush 對應）----
# ROM 端 05:8E3F 改成找悟空紀錄；Rush 的等級上限掛點（trial_win，05:8E3F）原本處理第一筆並以 Y=0 跳回 05:8E55，
# 05:8E55 已改為 LDA $0B02,Y：這裡改成處理悟空紀錄、X/Y 設為該紀錄位移。悟空排第一時與原本相同。
edit(LEVELS, [
("""fn trial_win(ctx: &mut Ctx<'_>) {
    if let Some(cap) = level_cap(ctx)
        && let Some((record, id)) = record_of(ctx, 0)
    {""",
"""/// T60: the trial is Goku's, but Frieza or Ginyu may stand first in the party: the record whose character is Goku (12 slots, the
/// first one if he is not there), as the ROM's own fix finds it.
fn goku_record_offset(ctx: &Ctx<'_>) -> u16 {
    (0..12u16)
        .map(|slot| slot * 0x20)
        .find(|&at| {
            let record = party_record(0) + u32::from(at);
            ctx.peek8(record) != 0 && ctx.peek8(record + CHARACTER) == 0
        })
        .unwrap_or(0)
}

fn trial_win(ctx: &mut Ctx<'_>) {
    let goku = goku_record_offset(ctx);
    if let Some(cap) = level_cap(ctx)
        && let Some((record, id)) = record_of(ctx, goku)
    {"""),
("""        level_up_record(ctx, record, id, cap);
        ctx.set_x(0);
        ctx.set_y(0);
        ctx.resume_at(TRIAL_WIN_DONE);""",
"""        level_up_record(ctx, record, id, cap);
        ctx.set_x(goku);
        ctx.set_y(goku);
        ctx.resume_at(TRIAL_WIN_DONE);"""),
])

# ---- 2026-12-14：BP 上限 9,999,999 → 16,777,215，原版畫面顯示封頂 9,999,999（ROM fix_bp_cap.py 的 Rush 對應）----
# - 界王拳（上方 t60_boost_end_wrapper）與悟飯形態 1/10 快照門檻（T60_BP_TOP）已改成新上限。
# - 自由成長的寬 BP（高位不為 0）在原版圖塊畫面（戰鬥 HUD、選單）原本只顯示低 24 位元：數字轉換（06:E969）時，
#   若輸入剛好是某筆有高位紀錄的低 24 位元，改當成 16,777,215 轉換，ROM 的 06:EA27 再封頂顯示 9999999。
#   HD 畫面照自由成長規則顯示完整數值。
# - 存檔編輯器（未裝自由成長）BP 上限 9,999,999 → 16,777,215。
edit("crates/ssd-game/src/routines/bcd.rs", [
("""pub(crate) fn bin24_to_packed_bcd(ctx: &mut Ctx<'_>) {
    let mut bcd""",
"""pub(crate) fn bin24_to_packed_bcd(ctx: &mut Ctx<'_>) {
    if wide_bp_low(ctx) {
        for offset in 0..3 {
            ctx.write_dp8(offset, 0xFF);
        }
    }
    let mut bcd"""),
("""#[cfg(test)]
mod tests {
    use super::{Bcd, cost};""",
"""/// Whether the 24-bit value at `$00..$02` is the low 24 bits of a wide BP (a party, enemy or side record whose high part in the
/// mods block is not zero): the original's tile screens then show the top (the ROM caps the digits at 9999999), not the low bits.
pub(crate) fn wide_bp_low(ctx: &mut Ctx<'_>) -> bool {
    use crate::mods::state::{BLOCK, MARKER, MARKER_AT, enemy_record, party_record, record_high, side_record};
    if !MARKER.iter().enumerate().all(|(k, &byte)| ctx.peek8(MARKER_AT + k as u32) == byte) {
        return false;
    }
    let value = u32::from(ctx.read_dp8(0)) | u32::from(ctx.read_dp8(1)) << 8 | u32::from(ctx.read_dp8(2)) << 16;
    let records = (0..12).map(party_record).chain((0..5).map(enemy_record)).chain([side_record(false), side_record(true)]);
    for record in records {
        let Some(offset) = record_high(record) else { continue };
        let high = u16::from(ctx.peek8(BLOCK + offset as u32)) | u16::from(ctx.peek8(BLOCK + offset as u32 + 1)) << 8;
        let low = u32::from(ctx.peek8(record + 7)) | u32::from(ctx.peek8(record + 8)) << 8 | u32::from(ctx.peek8(record + 9)) << 16;
        if high != 0 && low == value {
            return true;
        }
    }
    false
}

#[cfg(test)]
mod tests {
    use super::{Bcd, cost};"""),
])
edit("crates/ssd-menus/src/saveedit.rs", [
("pub const BP_MAX: u32 = 9_999_999;", "pub const BP_MAX: u32 = 16_777_215;"),
])
edit("crates/ssd-menus/src/saveedit/tests.rs", [
("""    assert_eq!(gohan(&e).bp(), BP_MAX);
    assert_eq!(e.notice(), Some("BP stops at 9999999."));""",
"""    assert_eq!(gohan(&e).bp(), BP_MAX);
    assert_eq!(e.notice(), Some("BP stops at 16777215."));"""),
])

# ---- 2026-12-14：必殺技（超賽變身、極限爆發、力量提升）在自由成長的寬 BP 上照 40 位元計算 ----
# ROM（fix_bp_cap.py）只算低 24 位元、溢位封頂 16,777,215；自由成長（區塊 live）時改成完整 40 位元：
# - 25:B3B5 +6,000,000、25:B3CF +5,000,000、25:B3E1 ×2、25:9793 迴圈 ×次數（以上底數＝側紀錄 A），
#   22:C343 +6,000,000（底數＝$14C3 的隊伍紀錄）：算出 40 位元結果暫存；
#   25:9836（ROM 已把結果寫進側紀錄 A、隊伍紀錄 Y、快照 X）：ROM 寫入的低位等於「結果封頂 24 位元」才採用，三處改寫 40 位元。
# - 力量提升 05:A746（22:A4C0 依 $14C2 bit0 與單位 2F 決定加 BP、BP/2 或 BP/4）→ 13:F6B3：側紀錄 Y 改寫 40 位元。
# - T60 戰鬥結束扣回變身增量（25:9A00 記下快照、25:9A80 算增量、25:9B00 從快照扣回）：25:9A33 記下快照的高位，
#   25:9BAC 以 40 位元重算「快照 −（最後結果 − 變身前快照）」。
# 暫存放在 T60 區（SSDt 標記，+0xC4..+0xD7，不存檔），區塊沒 live 時一律不動（ROM 照 24 位元封頂）。
# 2026-12-15 修正：寬 BP（高位非 0）時 ROM 只看得到低 24 位元，倍增類（×2、×1.5、×次數）的 ROM 結果是「低位運算」而不是
# 「40 位元結果封頂」，舊比對永遠不符 → 力量提升、極限爆發只加了低位。改為在算 40 位元結果時，同時記下 ROM 對低位
# 應算出的 24 位元結果（封頂或捨去進位都接受），寫入的值相符才採用 40 位元結果。
edit(LEVELS, [
("const T60_AREA_END: u32 = T60_SNAPSHOT_BACKUPS + 2 * T60_SNAPSHOT_IDS as u32;",
 """const T60_AREA_END: u32 = BLOCK + 0xD8;
/// The moves' 40-bit results (T60's area, after the snapshot backups, which end at `+0xC2`): the pending kind (1: a move's result
/// for `25:9836`, 2: a power-up's for `13:F6B3`), its BP, the move's last result and the high part of the snapshot before the
/// battle's first move (for the take-back at `25:9BAC`), and whether those two are this battle's.
const MOVE_PENDING: u32 = BLOCK + 0xC4;
const MOVE_BP: u32 = BLOCK + 0xC5;
const MOVE_LAST: u32 = BLOCK + 0xCA;
const MOVE_PRE_HIGH: u32 = BLOCK + 0xCF;
const MOVE_REVERT_LIVE: u32 = BLOCK + 0xD1;
/// The 24-bit results the ROM may write for the pending move, worked out on the low 24 bits it sees: capped, then wrapped.
const MOVE_ROM: u32 = BLOCK + 0xD2;
const _: () = assert!(T60_SNAPSHOT_BACKUPS + 2 * T60_SNAPSHOT_IDS as u32 <= MOVE_PENDING && MOVE_ROM + 5 < T60_AREA_END);"""),
("""/// A hook that takes the CPU in whatever widths it comes (T60's code is entered in either).
fn patch_any(""",
 """/// `25:B3B5`, `25:B3CF`, `25:B3E1`: the ends of the moves' +6,000,000, +5,000,000 and doubling of side A's BP (`25:B39D..B3E4`).
const MOVE_ADD_6M: u32 = 0x25_B3B5;
const MOVE_ADD_5M: u32 = 0x25_B3CF;
const MOVE_DOUBLE: u32 = 0x25_B3E1;
/// `25:9793`: the start of the loop that adds side A's BP `$7E:FAEB` times (from `25:B38A`, with zero in A).
const MOVE_LOOP: u32 = 0x25_9793;
/// `22:C343`: after the +6,000,000 to the BP of the party record at `$14C3` (`22:C320..C342`).
const MOVE_RECORD_6M: u32 = 0x22_C343;
/// `25:9836`: after the move's result went into side A, the party record at `Y` and the snapshot at `$7E:4C00 + X`.
const MOVE_STORED: u32 = 0x25_9836;
/// `25:9A33`: T60 keeps the snapshot of character `X / 3` before the battle's first move in `$7E:FB20..FB22`.
const MOVE_PRE_KEPT: u32 = 0x25_9A33;
/// `25:9BAC`: T60 took the moves' gain back from the snapshot at `$7E:4C00 + X` (the snapshot before it in `$7E:FB29..FB2B`).
const MOVE_TAKEN_BACK: u32 = 0x25_9BAC;
/// `05:A746`: the power-up's add of `$00..$02` to the record at `Y` (`22:A4C0` set the addend), and `13:F6B3`, its end.
const POWER_UP_ADD: u32 = 0x05_A746;
const POWER_UP_END: u32 = 0x13_F6B3;
const MOVE_COUNT: u32 = 0x7E_FAEB;
const MOVE_PRE_LOW: u32 = 0x7E_FB20;
const SNAPSHOT_BEFORE_TAKE_BACK: u32 = 0x7E_FB29;
const POWER_UP_HALVES: u32 = 0x7E_14C2;
const MAX_WIDE_BP: u64 = (1 << 40) - 1;

fn read40(ctx: &Ctx<'_>, at: u32) -> u64 {
    (0..5).fold(0, |bp, k| bp | u64::from(ctx.peek8(at + k)) << (8 * k))
}

fn write40(ctx: &mut Ctx<'_>, at: u32, bp: u64) {
    for k in 0..5 {
        ctx.write8(at + k, (bp >> (8 * k)) as u8);
    }
}

/// Keeps a move's 40-bit result for the hook at its end (`kind` 1: `25:9836`, 2: `13:F6B3`), with `rom`, the same move on the
/// low 24 bits the ROM sees: the ROM writes that capped at 24 bits, or its low 24 bits (both are kept).
fn keep_move_bp(ctx: &mut Ctx<'_>, kind: u8, bp: u64, rom: u64) {
    make_t60_area_live(ctx);
    ctx.write8(MOVE_PENDING, kind);
    write40(ctx, MOVE_BP, bp.min(MAX_WIDE_BP));
    write24(ctx, MOVE_ROM, rom.min(0xFF_FFFF) as u32);
    write24(ctx, MOVE_ROM + 3, (rom & 0xFF_FFFF) as u32);
}

/// The kept result of `kind`, once (the pending mark is cleared), when the ROM's 24-bit write is the same move on its low bits.
fn take_move_bp(ctx: &mut Ctx<'_>, kind: u8, stored: u32) -> Option<u64> {
    if !block_live_ctx(ctx) || !t60_area_live(ctx) || ctx.peek8(MOVE_PENDING) != kind {
        return None;
    }
    ctx.write8(MOVE_PENDING, 0);
    let bp = read40(ctx, MOVE_BP);
    (stored == peek24(ctx, MOVE_ROM) || stored == peek24(ctx, MOVE_ROM + 3)).then_some(bp)
}

fn t60_move_add_6m(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx) {
        let bp = bp_of(ctx, SIDE_A).saturating_add(6_000_000);
        let rom = u64::from(peek24(ctx, SIDE_A + BP)) + 6_000_000;
        keep_move_bp(ctx, 1, bp, rom);
    }
    ctx.resume_at(MOVE_ADD_6M);
}

fn t60_move_add_5m(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx) {
        let bp = bp_of(ctx, SIDE_A).saturating_add(5_000_000);
        let rom = u64::from(peek24(ctx, SIDE_A + BP)) + 5_000_000;
        keep_move_bp(ctx, 1, bp, rom);
    }
    ctx.resume_at(MOVE_ADD_5M);
}

fn t60_move_double(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx) {
        let bp = bp_of(ctx, SIDE_A).saturating_mul(2);
        let rom = u64::from(peek24(ctx, SIDE_A + BP)) * 2;
        keep_move_bp(ctx, 1, bp, rom);
    }
    ctx.resume_at(MOVE_DOUBLE);
}

fn t60_move_loop(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx) {
        let count = u64::from(ctx.peek8(MOVE_COUNT));
        let bp = bp_of(ctx, SIDE_A).saturating_mul(count);
        let rom = u64::from(peek24(ctx, SIDE_A + BP)) * count;
        keep_move_bp(ctx, 1, bp, rom);
    }
    ctx.resume_at(MOVE_LOOP);
}

fn t60_move_record_6m(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx)
        && let Some(record) = t60_record(u32::from(ctx.peek16(PARTY_OFFSET)))
    {
        let bp = bp_of(ctx, record).saturating_add(6_000_000);
        let rom = u64::from(peek24(ctx, record + BP)) + 6_000_000;
        keep_move_bp(ctx, 1, bp, rom);
    }
    ctx.resume_at(MOVE_RECORD_6M);
}

/// `25:9836`: side A, the party record at `Y` and the snapshot at `X` take the 40-bit result.
fn t60_move_stored(ctx: &mut Ctx<'_>) {
    let stored = peek24(ctx, SIDE_A + BP);
    if let Some(bp) = take_move_bp(ctx, 1, stored) {
        set_bp(ctx, SIDE_A, bp);
        if let Some(record) = u32::from(ctx.y()).checked_sub(0x0B00).and_then(t60_record) {
            set_bp(ctx, record, bp);
        }
        let x = u32::from(ctx.x());
        if x % 3 == 0 && x / 3 < u32::from(T60_SNAPSHOT_IDS) {
            set_snapshot(ctx, (x / 3) as u8, bp);
        }
        write40(ctx, MOVE_LAST, bp);
    }
    ctx.resume_at(MOVE_STORED);
}

/// `25:9A33`: the high part of the snapshot T60 keeps before the battle's first move; the last result starts as that snapshot.
fn t60_move_pre_kept(ctx: &mut Ctx<'_>) {
    let x = u32::from(ctx.x());
    if block_live_ctx(ctx) && x % 3 == 0 && x / 3 < u32::from(T60_SNAPSHOT_IDS) {
        let high = snapshot_high_of(ctx, (x / 3) as u8);
        make_t60_area_live(ctx);
        ctx.write16(MOVE_PRE_HIGH, high);
        let pre = super::state::wide(peek24(ctx, MOVE_PRE_LOW), high);
        write40(ctx, MOVE_LAST, pre);
        ctx.write8(MOVE_REVERT_LIVE, 1);
    }
    ctx.resume_at(MOVE_PRE_KEPT);
}

/// `25:9BAC`: the take-back on 40 bits: the snapshot before it, less the last result over the snapshot before the first move.
fn t60_move_taken_back(ctx: &mut Ctx<'_>) {
    let x = u32::from(ctx.x());
    if block_live_ctx(ctx)
        && t60_area_live(ctx)
        && ctx.peek8(MOVE_REVERT_LIVE) == 1
        && x % 3 == 0
        && x / 3 < u32::from(T60_SNAPSHOT_IDS)
    {
        let id = (x / 3) as u8;
        ctx.write8(MOVE_REVERT_LIVE, 0);
        let pre = super::state::wide(peek24(ctx, MOVE_PRE_LOW), ctx.peek16(MOVE_PRE_HIGH));
        let gain = read40(ctx, MOVE_LAST).saturating_sub(pre);
        let before = super::state::wide(peek24(ctx, SNAPSHOT_BEFORE_TAKE_BACK), snapshot_high_of(ctx, id));
        set_snapshot(ctx, id, before.saturating_sub(gain));
    }
    ctx.resume_at(MOVE_TAKEN_BACK);
}

/// The record a power-up adds to: side A or B, or a party or enemy record (`Y`, data bank `$7E`).
fn power_up_record(ctx: &Ctx<'_>) -> Option<u32> {
    let record = 0x7E_0000 + u32::from(ctx.y());
    record_high(record).map(|_| record)
}

/// `05:A746`: the power-up's 40-bit result, as `22:A4C0` picks the addend: the BP, or its half when `$14C2` bit 0 is set (a
/// quarter for unit `$2F`).
fn t60_power_up_add(ctx: &mut Ctx<'_>) {
    if block_live_ctx(ctx)
        && let Some(record) = power_up_record(ctx)
    {
        let old = bp_of(ctx, record);
        let shift = if ctx.peek8(POWER_UP_HALVES) & 1 == 0 {
            0
        } else if ctx.peek8(record + 1) == 0x2F {
            2
        } else {
            1
        };
        let low = u64::from(peek24(ctx, record + BP));
        keep_move_bp(ctx, 2, old.saturating_add(old >> shift), low + (low >> shift));
    }
    ctx.resume_at(POWER_UP_ADD);
}

/// `13:F6B3`: the record of the power-up takes its 40-bit result.
fn t60_power_up_end(ctx: &mut Ctx<'_>) {
    if let Some(record) = power_up_record(ctx) {
        let stored = peek24(ctx, record + BP);
        if let Some(bp) = take_move_bp(ctx, 2, stored) {
            set_bp(ctx, record, bp);
        }
    }
    ctx.resume_at(POWER_UP_END);
}

/// `06:E96B`, the conversion's first instruction after its `SEP #$20` (the loop goes back to `06:E973`, so this runs once a
/// call): the routine is in `verify` mode, so the original does the conversion and the Rust one's check of a wide BP never
/// shows. A value that is the low 24 bits of a wide BP is converted as 16,777,215 here, and the ROM's `06:EA27` shows 9999999.
fn wide_bp_shown(ctx: &mut Ctx<'_>) {
    if crate::routines::bcd::wide_bp_low(ctx) {
        for offset in 0..3 {
            ctx.write_dp8(offset, 0xFF);
        }
    }
    ctx.resume_at(WIDE_BP_SHOWN);
}

const WIDE_BP_SHOWN: u32 = 0x06_E96B;

/// A hook that takes the CPU in whatever widths it comes (T60's code is entered in either).
fn patch_any("""),
("""        patch_any("mod_t60_record_restored", T60_RECORD_RESTORED, t60_record_restored),
    ]""",
 """        patch_any("mod_t60_record_restored", T60_RECORD_RESTORED, t60_record_restored),
        patch_any("mod_t60_move_add_6m", MOVE_ADD_6M, t60_move_add_6m),
        patch_any("mod_t60_move_add_5m", MOVE_ADD_5M, t60_move_add_5m),
        patch_any("mod_t60_move_double", MOVE_DOUBLE, t60_move_double),
        patch_any("mod_t60_move_loop", MOVE_LOOP, t60_move_loop),
        patch_any("mod_t60_move_record_6m", MOVE_RECORD_6M, t60_move_record_6m),
        patch_any("mod_t60_move_stored", MOVE_STORED, t60_move_stored),
        patch_any("mod_t60_move_pre_kept", MOVE_PRE_KEPT, t60_move_pre_kept),
        patch_any("mod_t60_move_taken_back", MOVE_TAKEN_BACK, t60_move_taken_back),
        patch_any("mod_t60_power_up_add", POWER_UP_ADD, t60_power_up_add),
        patch_any("mod_t60_power_up_end", POWER_UP_END, t60_power_up_end),
        patch_any("mod_wide_bp_shown", WIDE_BP_SHOWN, wide_bp_shown),
    ]"""),
])

# ---- 2026-12-14：讀檔綁定存檔欄時，兩欄的道具清單與金錢相同會綁到第一欄 ----
# 讀取 02 欄卻套用 01 欄的背包、作弊與自由成長（寬 BP、等級）狀態。改為在符合的欄位中，挑存檔影像
# （WRAM 7E:2800 起 IMAGE_LEN 位元組，遊戲讀檔時剛複製進來）與 WRAM 相同位元組最多的一欄。
edit("crates/ssd-game/src/menu/keeper.rs", [
("""        let matched = sram.and_then(|sram| {
            (0..3_u8)
                .find(|&slot| good(sram, slot) && slot_matches(sram, slot, wram))
                .map(|slot| (slot, checksum_of(sram, slot)))
        });""",
"""        let matched = sram.and_then(|sram| {
            loaded_slot(sram, wram).map(|slot| (slot, checksum_of(sram, slot)))
        });"""),
("""        let copied = continued.then_some(sram).flatten().and_then(|sram| {
            (0..3_u8)
                .find(|&slot| good(sram, slot) && slot_matches(sram, slot, wram))
                .map(|slot| Save { slot, checksum: checksum_of(sram, slot) })
        });""",
"""        let copied = continued.then_some(sram).flatten().and_then(|sram| {
            loaded_slot(sram, wram).map(|slot| Save { slot, checksum: checksum_of(sram, slot) })
        });"""),
("""                let slot =
                    (0..3_u8).find(|&slot| good(sram, slot) && slot_matches(sram, slot, wram))?;""",
"""                let slot = loaded_slot(sram, wram)?;"""),
("""/// Whether the save slot holds the game's list and money: the count, the entries and their state
/// words, and the money, as work RAM has them when the game runs on the save.
fn slot_matches(""",
"""/// The good slot whose list and money work RAM has ([`slot_matches`]); of two or three such slots (the same list and money
/// saved twice), the one whose image (`$7E:2800`, which the game copies the loaded slot to) has the most bytes of work RAM's,
/// the first of equals. Taking the first match bound a load of slot 2 to slot 1 when both had the same list and money.
fn loaded_slot(sram: &[u8], wram: &[u8]) -> Option<u8> {
    let image_in_wram = (0x7E_2800 - 0x7E_0000) as usize;
    let score = |slot: u8| -> usize {
        let base = SLOT_BASES[usize::from(slot)];
        let saved = sram.get(base..base + IMAGE_LEN).unwrap_or(&[]);
        let live = wram.get(image_in_wram..image_in_wram + IMAGE_LEN).unwrap_or(&[]);
        saved.iter().zip(live).filter(|(a, b)| a == b).count()
    };
    let mut best: Option<(u8, usize)> = None;
    for slot in (0..3_u8).filter(|&slot| good(sram, slot) && slot_matches(sram, slot, wram)) {
        let here = score(slot);
        if best.is_none_or(|(_, top)| here > top) {
            best = Some((slot, here));
        }
    }
    best.map(|(slot, _)| slot)
}

/// Whether the save slot holds the game's list and money: the count, the entries and their state
/// words, and the money, as work RAM has them when the game runs on the save.
fn slot_matches("""),
])

# ---- 2026-12-15：BP 在原版圖塊畫面改顯示 8 位數實際數值（HD 窄字），畫面上限 99,999,999 ----
# 原版圖塊畫面的數字欄只有 7 格：06:EA27 把 10,000,000 以上封頂顯示 9999999；T60 的敵方面板（25:8F0F 起，數字轉換 25:9027
# 轉出 8 位，25:8FAD 只印第 2 位起的 7 位）則直接截掉千萬位（16,000,000 顯示 6000000）。
# - 遊戲端：25:8FB3 敵方面板的 BP 達 10,000,000 時改印 9999999（與 EA27 一致）；06:E969 每次轉換記下完整數值（含自由成長的高位），
#   01:91FB（印在 7E:3000+X）、1D:84B8（印在 [$10]）與敵方面板（7E:31A6）把「位置、數值（上限 99,999,999）」記進 7F:F280 表（SSDw）。
# - HD 端：翻譯層在該位置看到 7 格「9」時，以紙色蓋掉，改畫 8 位數窄字。實際戰鬥數值不受影響。
edit("crates/ssd-game/src/routines/bcd.rs", [
("""#[cfg(test)]
mod tests {
    use super::{Bcd, cost};""",
"""/// The table of the numbers the original's tile screens show (`$7F:F280`, free work RAM after the cheats' block): its
/// marker, the last value `06:E969` converted (40 bits, a wide BP's high part included), and [`SHOWN_SLOTS`] entries of a
/// tile map offset (into the buffer at `$7E:3000`, `$FFFF` for none) and the value shown there, at most [`SHOWN_MAX`].
/// The HD text draws a value of 10,000,000 or more over the seven cells of nines the original shows for it.
pub(crate) const SHOWN_MARKER_AT: u32 = 0x7F_F280;
pub(crate) const SHOWN_MARKER: [u8; 4] = *b"SSDw";
const SHOWN_LAST: u32 = 0x7F_F284;
const SHOWN_ENTRIES: u32 = 0x7F_F290;
const SHOWN_SLOTS: u32 = 8;
const SHOWN_MAX: u64 = 99_999_999;

fn shown_live(ctx: &Ctx<'_>) -> bool {
    SHOWN_MARKER.iter().enumerate().all(|(k, &byte)| ctx.peek8(SHOWN_MARKER_AT + k as u32) == byte)
}

fn make_shown_live(ctx: &mut Ctx<'_>) {
    if shown_live(ctx) {
        return;
    }
    for at in SHOWN_LAST..SHOWN_ENTRIES {
        ctx.write8(at, 0);
    }
    for slot in 0..SHOWN_SLOTS {
        let at = SHOWN_ENTRIES + 6 * slot;
        ctx.write16(at, 0xFFFF);
        ctx.write16(at + 2, 0);
        ctx.write16(at + 4, 0);
    }
    for (k, &byte) in SHOWN_MARKER.iter().enumerate() {
        ctx.write8(SHOWN_MARKER_AT + k as u32, byte);
    }
}

/// The value at `$00..$02` with the high part of the wide BP whose low 24 bits it is ([`wide_bp_low`]), else as it is.
fn full_value(ctx: &Ctx<'_>) -> u64 {
    use crate::mods::state::{BLOCK, MARKER, MARKER_AT, enemy_record, party_record, record_high, side_record};
    let value = u32::from(ctx.peek_dp8(0)) | u32::from(ctx.peek_dp8(1)) << 8 | u32::from(ctx.peek_dp8(2)) << 16;
    if !MARKER.iter().enumerate().all(|(k, &byte)| ctx.peek8(MARKER_AT + k as u32) == byte) {
        return u64::from(value);
    }
    let records = (0..12).map(party_record).chain((0..5).map(enemy_record)).chain([side_record(false), side_record(true)]);
    for record in records {
        let Some(offset) = record_high(record) else { continue };
        let high = ctx.peek16(BLOCK + offset as u32);
        let low = u32::from(ctx.peek16(record + 7)) | u32::from(ctx.peek8(record + 9)) << 16;
        if high != 0 && low == value {
            return u64::from(value) | u64::from(high) << 24;
        }
    }
    u64::from(value)
}

/// Notes the value `06:E969` is about to convert (`$00..$02`, before a wide BP's low part is turned into the top).
pub(crate) fn note_converted(ctx: &mut Ctx<'_>) {
    let value = full_value(ctx);
    make_shown_live(ctx);
    for k in 0..5 {
        ctx.write8(SHOWN_LAST + k, (value >> (8 * k)) as u8);
    }
}

/// The last value [`note_converted`] noted (0 before any).
pub(crate) fn last_converted(ctx: &Ctx<'_>) -> u64 {
    if !shown_live(ctx) {
        return 0;
    }
    (0..5).fold(0_u64, |value, k| value | u64::from(ctx.peek8(SHOWN_LAST + k)) << (8 * k))
}

/// Notes that the tile map buffer shows `value` at `offset`: the entry of that offset, else a free one, else the oldest
/// (the entries move up one) takes it.
pub(crate) fn note_shown(ctx: &mut Ctx<'_>, offset: u16, value: u64) {
    make_shown_live(ctx);
    let offset_of = |ctx: &Ctx<'_>, slot: u32| ctx.peek16(SHOWN_ENTRIES + 6 * slot);
    let slot = (0..SHOWN_SLOTS)
        .find(|&slot| offset_of(ctx, slot) == offset)
        .or_else(|| (0..SHOWN_SLOTS).find(|&slot| offset_of(ctx, slot) == 0xFFFF));
    let slot = slot.unwrap_or_else(|| {
        for at in SHOWN_ENTRIES..SHOWN_ENTRIES + 6 * (SHOWN_SLOTS - 1) {
            let byte = ctx.peek8(at + 6);
            ctx.write8(at, byte);
        }
        SHOWN_SLOTS - 1
    });
    let shown = value.min(SHOWN_MAX) as u32;
    let at = SHOWN_ENTRIES + 6 * slot;
    ctx.write16(at, offset);
    ctx.write16(at + 2, shown as u16);
    ctx.write16(at + 4, (shown >> 16) as u16);
}

#[cfg(test)]
mod tests {
    use super::{Bcd, cost};"""),
("""pub(crate) fn bin24_to_packed_bcd(ctx: &mut Ctx<'_>) {
    if wide_bp_low(ctx) {""",
"""pub(crate) fn bin24_to_packed_bcd(ctx: &mut Ctx<'_>) {
    note_converted(ctx);
    if wide_bp_low(ctx) {"""),
])
edit(LEVELS, [
("""fn wide_bp_shown(ctx: &mut Ctx<'_>) {
    if crate::routines::bcd::wide_bp_low(ctx) {""",
"""fn wide_bp_shown(ctx: &mut Ctx<'_>) {
    crate::routines::bcd::note_converted(ctx);
    if crate::routines::bcd::wide_bp_low(ctx) {"""),
("""const WIDE_BP_SHOWN: u32 = 0x06_E96B;
""",
"""const WIDE_BP_SHOWN: u32 = 0x06_E96B;

/// `01:91FB`: the digits `06:EA27` made of the last conversion go into the tile map buffer at `$7E:3000 + X`.
fn shown_at_x(ctx: &mut Ctx<'_>) {
    let value = crate::routines::bcd::last_converted(ctx);
    let offset = ctx.x();
    crate::routines::bcd::note_shown(ctx, offset, value);
    ctx.resume_at(SHOWN_AT_X);
}

const SHOWN_AT_X: u32 = 0x01_91FB;

/// `1D:84B8`: the battle panel's digits of the last conversion go to `[$10]` (the tile map buffer, `$7E:3000..37FF`).
fn shown_at_pointer(ctx: &mut Ctx<'_>) {
    let (address, bank) = (ctx.peek_dp16(0x10), ctx.peek_dp8(0x12));
    if bank == 0x7E && (0x3000..0x3800).contains(&address) {
        let value = crate::routines::bcd::last_converted(ctx);
        crate::routines::bcd::note_shown(ctx, address - 0x3000, value);
    }
    ctx.resume_at(SHOWN_AT_POINTER);
}

const SHOWN_AT_POINTER: u32 = 0x1D_84B8;

/// `25:8FB3`: T60's enemy panel prints the BP of the record at `DBR:FF08` from its eight digits (`DBR:FF10`, a word each) but
/// the first, which drops the ten millions; from 10,000,000 it prints 9999999, as `06:EA27` caps, and the panel's BP row is
/// `$7E:31A6` (the panel is copied to `$7E:3066`, rows `$40` apart).
fn enemy_panel_bp(ctx: &mut Ctx<'_>) {
    let record = 0x7E_0000 + u32::from(ctx.peek_db16(0xFF08));
    let value = bp_of(ctx, record);
    if value >= 10_000_000 {
        for digit in 1..8_u16 {
            ctx.write_db16(0xFF10 + 2 * digit, 9);
        }
    }
    crate::routines::bcd::note_shown(ctx, 0x01A6, value);
    ctx.resume_at(ENEMY_PANEL_BP);
}

const ENEMY_PANEL_BP: u32 = 0x25_8FB3;
"""),
("""        patch_any("mod_wide_bp_shown", WIDE_BP_SHOWN, wide_bp_shown),
    ]""",
"""        patch_any("mod_wide_bp_shown", WIDE_BP_SHOWN, wide_bp_shown),
        patch_any("mod_shown_at_x", SHOWN_AT_X, shown_at_x),
        patch_any("mod_shown_at_pointer", SHOWN_AT_POINTER, shown_at_pointer),
        patch_any("mod_enemy_panel_bp", ENEMY_PANEL_BP, enemy_panel_bp),
    ]"""),
])
edit("crates/ssd-catalogue/src/engine.rs", [
("""    pub shown_items: Vec<u8>,
    pub changes: u32,""",
"""    pub shown_items: Vec<u8>,
    pub changes: u32,
    /// The numbers the original's tile screens show, as the game noted them (`$7F:F280`, marker `SSDw`): the offset into
    /// the tile map buffer at `$7E:3000` and the value (at most 99,999,999). Empty without the marker.
    pub numbers: Vec<(u16, u32)>,"""),
("""        shown_items: Vec::new(),
        changes: 0,
    }""",
"""        shown_items: Vec::new(),
        changes: 0,
        numbers: shown_numbers(wram),
    }"""),
("""pub fn object_lists_after(wram: &[u8], before: &ObjectLists) -> ObjectLists {""",
"""/// The entries of the game's table of numbers shown (see [`ObjectLists::numbers`]).
fn shown_numbers(wram: &[u8]) -> Vec<(u16, u32)> {
    if (0..4_u32).any(|k| byte(wram, 0x7F_F280 + k) != Some(b"SSDw"[k as usize])) {
        return Vec::new();
    }
    (0..8_u32)
        .filter_map(|slot| {
            let at = 0x7F_F290 + 6 * slot;
            let offset = word(wram, at)?;
            let value = u32::from(word(wram, at + 2)?) | u32::from(word(wram, at + 4)?) << 16;
            (offset != 0xFFFF).then_some((offset, value))
        })
        .collect()
}

pub fn object_lists_after(wram: &[u8], before: &ObjectLists) -> ObjectLists {"""),
])
edit("crates/ssd-hd/src/translate.rs", [
("""pub(crate) struct TileRow {
    pub x: i32,
    pub y: i32,
    pub tiles: Vec<u16>,
    pub above: Vec<u16>,
}""",
"""pub(crate) struct TileRow {
    pub x: i32,
    pub y: i32,
    pub tiles: Vec<u16>,
    pub above: Vec<u16>,
    /// The tile map row of the tiles and the map column of the first (its 8-pixel column of the BG).
    pub map_row: u16,
    pub map_col: u16,
    /// The VRAM word address of the BG's characters.
    pub char_base: u16,
}"""),
("""            rows.push(TileRow {
                x: -i32::from(h % 8),
                y,
                tiles: row(v),
                above: row(v.wrapping_sub(8)),
            });""",
"""            rows.push(TileRow {
                x: -i32::from(h % 8),
                y,
                tiles: row(v),
                above: row(v.wrapping_sub(8)),
                map_row: v / 8,
                map_col: h / 8,
                char_base: regs.bg_char_base[bg],
            });"""),
("""        TileRow { x: 0, y: 136, tiles, above }""",
"""        TileRow { x: 0, y: 136, tiles, above, map_row: 17, map_col: 0, char_base: 0 }"""),
("""        if self.overlay.table.text(CHASE_DAMAGE_KEY).is_some() {
            draw_chase_damage(&self.overlay, target, cells, &rows, window_x);
        }""",
"""        if self.overlay.table.text(CHASE_DAMAGE_KEY).is_some() {
            draw_chase_damage(&self.overlay, target, cells, &rows, window_x);
        }
        if !self.objects.numbers.is_empty() {
            draw_wide_numbers(target, cells, &rows, window_x, &self.objects.numbers);
        }"""),
("""/// Draws the translation of the chase's damage label (`screen:chase_damage`) where `rows` show it""",
"""/// The tile of the digit 9 on the original's tile screens (`$80 + 9`): a number of 10,000,000 or more shows as seven.
const NINE: u16 = 0x89;
const SHOWN_CELLS: usize = 7;
const SHOWN_WIDE: u32 = 10_000_000;

/// Draws the numbers of 10,000,000 or more the game noted (`numbers`: tile map offsets into `$7E:3000` and values) where
/// `rows` show the seven nines the original shows for them: the seven cells take the paper of the text cells there, and
/// the value's eight digits are drawn across them, narrowed to fit, in their ink.
fn draw_wide_numbers(
    target: &mut Target<'_>,
    cells: &[TextCell],
    rows: &[TileRow],
    window_x: i32,
    numbers: &[(u16, u32)],
) {
    for &(offset, value) in numbers.iter().filter(|(_, value)| *value >= SHOWN_WIDE) {
        let (map_row, map_col) = ((offset / 64) % 32, (offset % 64) / 2);
        for row in rows.iter().filter(|row| row.map_row % 32 == map_row) {
            let at = usize::from((map_col + 32 - row.map_col % 32) % 32);
            let Some(run) = row.tiles.get(at..at + SHOWN_CELLS) else { continue };
            if run.iter().any(|&tile| tile != NINE) {
                continue;
            }
            let (x0, y) = (window_x + row.x + 8 * at as i32, row.y);
            let width = 8 * SHOWN_CELLS as i32;
            let on_run: Vec<&TextCell> = cells
                .iter()
                .filter(|cell| {
                    cell.y == y && cell.glyph != BLANK && cell.glyph < CARD_BASE && (x0..x0 + width).contains(&cell.x)
                })
                .collect();
            let (Some(ink), Some(paper)) =
                (most(on_run.iter().map(|cell| cell.fg)), most(on_run.iter().map(|cell| cell.bg)))
            else {
                continue;
            };
            target.fill((x0, y), (x0 + width, y + 8), paper);
            clear_rim(target, (x0, y), (x0 + width, y + 8), paper, ink);
            let text = value.to_string();
            let pitch = width as f32 / text.len() as f32;
            let s = target.scale;
            let margin = crate::font::MARGIN as i32;
            for (k, ch) in text.chars().enumerate() {
                // (the HD text font's glyph, as the other digits are drawn, narrowed to the pitch)
                let Some((w, h, alpha)) = crate::font::narrow_mask(s, ch, pitch / 8.0) else { continue };
                let left = ((x0 as f32 + pitch * k as f32 - margin as f32) * s as f32).round() as i32;
                let top = (y - margin) * s as i32;
                for my in 0..h {
                    for mx in 0..w {
                        let a = u32::from(alpha[my * w + mx]);
                        if a == 0 {
                            continue;
                        }
                        target.blend_pixel_hd((left + mx as i32, top + my as i32), ink, a);
                    }
                }
            }
        }
    }
}

impl Target<'_> {
    /// Blends `colour` over the HD pixel `(x, y)` with the coverage `alpha` (0 to 255).
    fn blend_pixel_hd(&mut self, (x, y): (i32, i32), colour: [u8; 3], alpha: u32) {
        let (w, h) = (self.width as i32, self.height() as i32);
        if !(0..w).contains(&x) || !(0..h).contains(&y) {
            return;
        }
        let at = (y as usize * self.width + x as usize) * 4;
        for n in 0..3 {
            let under = u32::from(self.rgba[at + n]);
            self.rgba[at + n] = ((under * (255 - alpha) + u32::from(colour[n]) * alpha + 127) / 255) as u8;
        }
    }
}

/// The pixels just outside the box `(x0, y0)..(x1, y1)` (1x) that are a blend of `paper` and `ink` (the edge of the
/// original digits the HD picture smooths over the box's border) take `paper`; anything else there stays.
fn clear_rim(target: &mut Target<'_>, (x0, y0): (i32, i32), (x1, y1): (i32, i32), paper: [u8; 3], ink: [u8; 3]) {
    let s = target.scale as i32;
    let rim = (s / 2).max(1);
    let (w, h) = (target.width as i32, target.height() as i32);
    let d: [f32; 3] = std::array::from_fn(|k| f32::from(ink[k]) - f32::from(paper[k]));
    let length = d.iter().map(|v| v * v).sum::<f32>();
    if length == 0.0 {
        return;
    }
    let (left, top, right, bottom) = (x0 * s, y0 * s, x1 * s, y1 * s);
    for y in (top - rim).max(0)..(bottom + rim).min(h) {
        for x in (left - rim).max(0)..(right + rim).min(w) {
            if (left..right).contains(&x) && (top..bottom).contains(&y) {
                continue;
            }
            let at = (y as usize * target.width + x as usize) * 4;
            let pixel: [f32; 3] = std::array::from_fn(|k| f32::from(target.rgba[at + k]) - f32::from(paper[k]));
            let t = pixel.iter().zip(&d).map(|(p, q)| p * q).sum::<f32>() / length;
            let off = pixel.iter().zip(&d).map(|(p, q)| (p - t * q) * (p - t * q)).sum::<f32>();
            if (0.0..0.5).contains(&t) && off < 24.0 * 24.0 {
                target.rgba[at..at + 3].copy_from_slice(&paper);
            }
        }
    }
}

/// Draws the translation of the chase's damage label (`screen:chase_damage`) where `rows` show it"""),
])

# ---- 2026-12-15：四隻以上敵人時，BG 繪製的敵人（陣形兩端）的精靈影子貼著色盤 3 以上的敵人，HD 畫成黑塊 ----
# 那種影子是 4 個 8x8 精靈拼成的 32x8 尖頭橢圓（填滿 36.7%），單獨一群時以素材比對畫出；貼著別的敵人時與其身體同群，
# 拆影子只認 ellipse()（填滿 ≥45%）而拆不出來，整群沒有素材，影子就畫成原圖的黑塊。拆分時另認「寬而低、每列一段、
# 先寬後窄、左右對稱、填滿 ≥30%」的單色暗塊（地面影子的形狀），拆出後照單獨一群時的方式比對素材。
edit("crates/ssd-hd/src/art/poses.rs", [
("""                .find(|shadow| shadow.shadow && below(shadow, &group))
            {
                pose.excluded = shadow.sprites;
                out.push(shadow);
            }""",
"""                .find(|shadow| shadow.shadow && below(shadow, &group))
            {
                pose.excluded = shadow.sprites;
                out.push(shadow);
            } else if !pose.shadow
                && let Some(shadow) = {
                    // (the dark flat pieces of one palette at a time: a shadow's pieces are of one palette, and the
                    // outline pieces of a fighter beside it, of another palette, are not taken with them)
                    let mut palettes: Vec<u8> = group.iter().map(|s| s.pal).collect();
                    palettes.sort_unstable();
                    palettes.dedup();
                    palettes.into_iter().find_map(|pal| {
                        let own: Vec<&Sprite> = group.iter().copied().filter(|s| s.pal == pal).collect();
                        shadow_candidates(&own, &colors)
                            .into_iter()
                            .filter_map(|piece| assemble(&piece, false, &colors))
                            .find(|shadow| {
                                shadow.sprites != pose.sprites
                                    && (shadow.shadow || ground_shape(&shadow.arr, shadow.w, shadow.h))
                                    && below(shadow, &group)
                            })
                    })
                }
            {
                // A ground shadow that touches another palette's pieces (the one under a fighter the formation draws
                // as BG tiles, beside the fighter in front of it): a pose of its own, as when alone
                pose.excluded = shadow.sprites;
                out.push(shadow);
            }"""),
("""/// Whether the opaque pixels of a `w` x `h` array are a ground shadow that is not one ellipse: the""",
"""/// Whether the opaque pixels of a `w` x `h` array have the shape of a ground shadow, its ends allowed narrower than
/// [`ellipse`] takes: wide and low, at least 30 percent of the box, one run of pixels in every row, the runs widening and then
/// narrowing, about as much to each side of the middle.
pub(super) fn ground_shape(arr: &[u8], w: usize, h: usize) -> bool {
    if 2 * w < 3 * h || h == 0 {
        return false;
    }
    let opaque = arr.iter().filter(|&&c| c != 0).count();
    if opaque < SHADOW_MIN || 100 * opaque < 30 * w * h {
        return false;
    }
    let (mut before, mut narrowing) = (0, false);
    let (mut first_run, mut widest, mut last_run) = (0, 0, 0);
    for (n, row) in arr.chunks(w).enumerate() {
        let Some(first) = row.iter().position(|&c| c != 0) else { return false };
        let last = row.iter().rposition(|&c| c != 0).unwrap_or(first);
        if row[first..=last].contains(&0) || (first + last + 1).abs_diff(w) > w / 4 + 2 {
            return false;
        }
        let run = last + 1 - first;
        if run < before {
            narrowing = true;
        } else if run > before && narrowing {
            return false;
        }
        before = run;
        widest = widest.max(run);
        if n == 0 {
            first_run = run;
        }
        last_run = run;
    }
    first_run < widest && last_run < widest
}

/// Whether the opaque pixels of a `w` x `h` array are a ground shadow that is not one ellipse: the"""),
("""    #[test]
    fn a_pose_is_trimmed_and_keyed_over_its_indexes_then_height_and_width() {""",
"""    #[test]
    fn the_shadow_of_four_pieces_under_a_bg_fighter_has_a_ground_shape() {
        // OBJ tiles 6 and 7 and their mirror images (T60's battle): 12, 22, 28, 32, 32, 28, 22, 12 pixels a row
        let runs = [12_usize, 22, 28, 32, 32, 28, 22, 12];
        let mut arr = vec![0_u8; 32 * 8];
        for (y, run) in runs.iter().enumerate() {
            for x in (32 - run) / 2..(32 + run) / 2 {
                arr[y * 32 + x] = 1;
            }
        }
        assert!(!ellipse(&arr, 32, 8), "36 percent of its box");
        assert!(ground_shape(&arr, 32, 8));
        assert!(!ground_shape(&vec![1_u8; 32 * 8], 32, 8), "a box does not narrow");
    }

    #[test]
    fn a_pose_is_trimmed_and_keyed_over_its_indexes_then_height_and_width() {"""),
])

# ---- 診斷（SSD_POSE_DIAG）：每幀精靈與姿勢判定，內容改變時印出（最多 80 次） ----
edit("crates/ssd-hd/src/art.rs", [
("""        self.pose_sprites = all_masks.iter().map(|&(mask, _)| mask).collect();
        self.stats.poses = stats;""",
"""        if std::env::var_os("SSD_POSE_DIAG").is_some() {
            diag_poses(&stats, &sprites, &log.cgram_start);
        }
        self.pose_sprites = all_masks.iter().map(|&(mask, _)| mask).collect();
        self.stats.poses = stats;"""),
("""/// What one pose of a frame came to.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PoseStat {""",
"""/// (diagnostics, `SSD_POSE_DIAG`) Prints the frame's sprites (with their pixels) and what each pose came to, when
/// they differ from the last frame printed; at most 80 frames.
fn diag_poses(stats: &[PoseStat], sprites: &[poses::Sprite], cgram: &[u16]) {
    use std::fmt::Write as _;
    static LAST: std::sync::Mutex<String> = std::sync::Mutex::new(String::new());
    static COUNT: std::sync::atomic::AtomicU32 = std::sync::atomic::AtomicU32::new(0);
    let mut text = String::new();
    for s in sprites {
        let _ = write!(text, "S {} {},{} {}x{} p{} pr{} ", s.idx, s.x, s.y, s.w, s.h, s.pal, s.priority);
        for &c in &s.pix {
            let _ = write!(text, "{c:x}");
        }
        text.push('\\n');
    }
    for stat in stats {
        let _ = writeln!(text, "P {stat:?}");
    }
    let Ok(mut last) = LAST.lock() else { return };
    if *last == text {
        return;
    }
    let count = COUNT.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    let mut colours = String::new();
    for c in cgram {
        let _ = write!(colours, "{c:04x} ");
    }
    if let Some(path) = std::env::var_os("SSD_POSE_DIAG") {
        let _ = std::fs::write(path, format!("POSEDIAG {count}\\nC {colours}\\n{text}"));
    }
    *last = text;
}

/// What one pose of a frame came to.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PoseStat {"""),
])

# ---- 8 位數 BP：HD 文字字型（Share Tech Mono）的數字縮窄版 ----
edit("crates/ssd-hd/src/font.rs", [
("""fn dilate(canvas: &[f32], width: usize, height: usize, reach_x: usize, reach_y: usize) -> Vec<f32> {""",
"""/// The mask of the one-tile glyph of `character` in the HD text font at `scale`, as [`Font`] makes it (the same size
/// and cell place) but `narrow` times as wide (`(w, h, alpha)`): the eight digits of a number drawn over seven cells.
pub(crate) fn narrow_mask(scale: usize, character: char, narrow: f32) -> Option<(usize, usize, Vec<u8>)> {
    static FACE: OnceLock<Option<FontRef<'static>>> = OnceLock::new();
    let face = FACE.get_or_init(|| FontRef::try_from_slice(SHARE_TECH_MONO).ok()).as_ref()?;
    let (w, h) = ((8 + 2 * MARGIN) * scale, (8 + 2 * MARGIN) * scale);
    let per_pixel = SAMPLES.div_ceil(scale);
    let samples = scale * per_pixel;
    let (canvas_w, canvas_h) = (w * per_pixel, h * per_pixel);
    let mut canvas = vec![0_f32; canvas_w * canvas_h];
    let units = face.units_per_em()?;
    let em = EM * samples as f32;
    let height = em * face.height_unscaled() / units;
    let px = PxScale { x: height * STRETCH * narrow, y: height };
    let glyph = face.glyph_id(character).with_scale_and_position(
        px,
        point((MARGIN as f32 + ORIGIN_X * narrow) * samples as f32, (MARGIN as f32 + BASELINE) * samples as f32),
    );
    if let Some(outlined) = face.outline_glyph(glyph) {
        let bounds = outlined.px_bounds();
        outlined.draw(|x, y, coverage| {
            let (x, y) = (x as i32 + bounds.min.x as i32, y as i32 + bounds.min.y as i32);
            if (0..canvas_w as i32).contains(&x) && (0..canvas_h as i32).contains(&y) {
                canvas[y as usize * canvas_w + x as usize] = coverage;
            }
        });
    }
    let thick = dilate(&canvas, canvas_w, canvas_h, 1, 1);
    let mut alpha = vec![0_u8; w * h];
    let area = (per_pixel * per_pixel) as f32;
    for y in 0..h {
        for x in 0..w {
            let mut sum = 0.0;
            for sy in 0..per_pixel {
                for sx in 0..per_pixel {
                    sum += thick[(y * per_pixel + sy) * canvas_w + x * per_pixel + sx];
                }
            }
            alpha[y * w + x] = (sum / area * 255.0 + 0.5).min(255.0) as u8;
        }
    }
    Some((w, h, alpha))
}

fn dilate(canvas: &[f32], width: usize, height: usize, reach_x: usize, reach_y: usize) -> Vec<f32> {"""),
])

print("patch OK")

# ---- 2026-12-15（實機補測發現）----
# (1) 4~5 隻敵人時，後排敵人由 BG 圖層繪製（pose.bg）。原版 BG 人物的腳爪像素蓋在影子精靈前面；HD 的爪子形狀與原版不同，
#     原版爪子位置在 HD 爪子以外的像素既沒畫影子、也沒有人物圖 → 露出地面，影子上出現一個個小方塊（實機與無頭皆可見）。
#     SSD_SHADOW_DIAG 診斷確認：這些像素是「BG、優先權勝過影子精靈、無精靈」。
#     修正：影子輪廓（或平滑橢圓）內、落在 BG 繪製人物姿勢輪廓內的像素，比照被精靈人物蓋住的像素畫影子；
#     人物圖在影子之後才畫（draw_objects），不透明處照舊蓋在影子上。其他 BG 前景（非人物）不受影響。
# (2) HD 能力頁 BP 依使用者規則畫面上限 99,999,999（實際數值不變）。
edit("crates/ssd-hd/src/art/draw.rs", [
("""    shadows: &[&Pose],
    others: u128,
    x_offset: i32,
    clip: (i32, i32, i32, i32),
) {
    for &pose in shadows {""",
"""    shadows: &[&Pose],
    others: u128,
    bg_fighters: &[&Pose],
    x_offset: i32,
    clip: (i32, i32, i32, i32),
) {
    // Whether the frame pixel (fx, fy) is in the silhouette of a fighter the game draws as BG tiles (drawn after the
    // shadows, from its art: where its art is clear, the shadow under it shows)
    let in_bg_fighter = |fx: i32, fy: i32| {
        bg_fighters.iter().any(|f| {
            let (x, y) = (fx - f.org.0, fy - f.org.1 - ROW_OF_CAPTURE);
            x >= 0
                && y >= 0
                && x < f.w as i32
                && y < f.h as i32
                && f.arr[(y * f.w as i32 + x) as usize] != 0
        })
    };
    for &pose in shadows {"""),
("""                    covered.push(at);
                    solid[at] = f32::from(u8::from(inside));
                } else if here.oam == NO_OBJECT && here.beaten_by(pose.priority) {""",
"""                    covered.push(at);
                    solid[at] = f32::from(u8::from(inside));
                } else if (inside || smooth.is_some())
                    && here.oam == NO_OBJECT
                    && !here.beaten_by(pose.priority)
                    && in_bg_fighter(x0 + x, y0 + y)
                {
                    // Under a fighter drawn as BG tiles: the same
                    covered.push(at);
                    solid[at] = f32::from(u8::from(inside));
                } else if here.oam == NO_OBJECT && here.beaten_by(pose.priority) {"""),
])
edit("crates/ssd-hd/src/art.rs", [
("""        draw_shadows(&mut hd.rgba, scale, frame, &self.pixels, &shadows, others, x_offset, clip);""",
"""        let bg_fighters: Vec<&Pose> = found
            .iter()
            .filter(|(pose, at)| *at != SHADOW && pose.bg)
            .map(|(pose, _)| pose)
            .collect();
        draw_shadows(&mut hd.rgba, scale, frame, &self.pixels, &shadows, others, &bg_fighters, x_offset, clip);"""),
])
edit("crates/ssd-menus/src/screens/status.rs", [
("""        ("BP", member.bp.to_string()),""",
"""        ("BP", member.bp.min(99_999_999).to_string()),"""),
])

# ---- 2026-12-15：讀檔畫面（「用哪筆資料？」）的寬 BP ----
# 讀檔畫面由 ROM 讀存檔（SRAM）裡的 24 位元 BP 顯示；自由成長的高位只存在附檔（ssd.mods），所以 BP 超過 16,777,215 時
# 只顯示低 24 位元（實機：1.5 億顯示成 15782272）。修正：遊戲停在讀檔畫面（模式 $0E）時，主程式把三個存檔隊伍成員的
# 「低 24 位元＋高位」寫進 7F:F2C0（標記 SSDl，8 組各 5 位元組；ROM 對 7F:F220–F2EF 無存取），其他時候清空。
# 讀檔後的隊伍確認畫面是模式 $03（遊戲中的能力畫面也是 $03，但那時本局的 SSDm 區塊已啟用，不寫此表）。
# 數字轉換（06:E969）認得這張表：顯示值取完整數值，畫面上限 99,999,999（與其他畫面相同）。
edit("crates/ssd-game/src/routines/bcd.rs", [
("""pub(crate) fn wide_bp_low(ctx: &mut Ctx<'_>) -> bool {
    use crate::mods::state::{BLOCK, MARKER, MARKER_AT, enemy_record, party_record, record_high, side_record};
    if !MARKER.iter().enumerate().all(|(k, &byte)| ctx.peek8(MARKER_AT + k as u32) == byte) {
        return false;
    }
    let value = u32::from(ctx.read_dp8(0)) | u32::from(ctx.read_dp8(1)) << 8 | u32::from(ctx.read_dp8(2)) << 16;""",
"""pub(crate) fn wide_bp_low(ctx: &mut Ctx<'_>) -> bool {
    use crate::mods::state::{BLOCK, MARKER, MARKER_AT, enemy_record, party_record, record_high, side_record};
    let value = u32::from(ctx.read_dp8(0)) | u32::from(ctx.read_dp8(1)) << 8 | u32::from(ctx.read_dp8(2)) << 16;
    if saved_high(ctx, value) != 0 {
        return true;
    }
    if !MARKER.iter().enumerate().all(|(k, &byte)| ctx.peek8(MARKER_AT + k as u32) == byte) {
        return false;
    }"""),
("""pub(crate) const SHOWN_MARKER_AT: u32 = 0x7F_F280;""",
"""/// The Continue screen's wide BP (`$7F:F2C0`, marker `SSDl`): while the game shows the saves to load, the host writes there
/// the low 24 bits and the high part of each wide BP of the saves' parties (the high parts are kept by the sidecar, not by
/// the battery save the screen reads), [`SAVED_SLOTS`] entries of 5 bytes; elsewhere the marker is clear.
pub(crate) const SAVED_MARKER_AT: u32 = 0x7F_F2C0;
pub(crate) const SAVED_MARKER: [u8; 4] = *b"SSDl";
pub(crate) const SAVED_SLOTS: u32 = 8;

/// The high part of the saved wide BP whose low 24 bits are `value` (0 for none, or off the Continue screen).
fn saved_high(ctx: &Ctx<'_>, value: u32) -> u16 {
    if !SAVED_MARKER.iter().enumerate().all(|(k, &byte)| ctx.peek8(SAVED_MARKER_AT + k as u32) == byte) {
        return 0;
    }
    for slot in 0..SAVED_SLOTS {
        let at = SAVED_MARKER_AT + 4 + 5 * slot;
        let low = u32::from(ctx.peek8(at)) | u32::from(ctx.peek8(at + 1)) << 8 | u32::from(ctx.peek8(at + 2)) << 16;
        let high = u16::from(ctx.peek8(at + 3)) | u16::from(ctx.peek8(at + 4)) << 8;
        if high != 0 && low == value {
            return high;
        }
    }
    0
}

pub(crate) const SHOWN_MARKER_AT: u32 = 0x7F_F280;"""),
("""    let value = u32::from(ctx.peek_dp8(0)) | u32::from(ctx.peek_dp8(1)) << 8 | u32::from(ctx.peek_dp8(2)) << 16;
    if !MARKER.iter().enumerate().all(|(k, &byte)| ctx.peek8(MARKER_AT + k as u32) == byte) {
        return u64::from(value);
    }""",
"""    let value = u32::from(ctx.peek_dp8(0)) | u32::from(ctx.peek_dp8(1)) << 8 | u32::from(ctx.peek_dp8(2)) << 16;
    let saved = saved_high(ctx, value);
    if saved != 0 {
        return u64::from(value) | u64::from(saved) << 24;
    }
    if !MARKER.iter().enumerate().all(|(k, &byte)| ctx.peek8(MARKER_AT + k as u32) == byte) {
        return u64::from(value);
    }"""),
])
edit("crates/ssd-game/src/menu/driver.rs", [
("""        let mut events = Vec::new();
        let bound_now = !self.keeper.bound() && self.binding == Binding::Auto;
        if bound_now {
            let fresh = probe.field_free() && probe.field_mode();
            events = self.keeper.bind(wram, labels, sram, &self.sidecar, fresh);
        }""",
"""        let mut events = Vec::new();
        let bound_now = !self.keeper.bound() && self.binding == Binding::Auto;
        if bound_now {
            let fresh = probe.field_free() && probe.field_mode();
            events = self.keeper.bind(wram, labels, sram, &self.sidecar, fresh);
        }
        events.extend(self.saved_wide_bp(wram, sram));"""),
("""    /// The mod state of the save the bag is bound to. The markers are cleared first,""",
"""    /// The table of the saves' wide BP for the Continue screen (`$7F:F2C0`, see `routines::bcd::saved_high`): on that screen
    /// (game mode `$0E`), the low 24 bits and the high part of each party member of a good save whose sidecar entry keeps
    /// a high part; elsewhere the table is cleared. Written only when work RAM differs.
    fn saved_wide_bp(&self, wram: &[u8], sram: Option<&[u8]>) -> Vec<HostEvent> {
        const AT: u32 = 0x7F_F2C0;
        const LEN: usize = 4 + 5 * 8;
        const PARTY_LIST: usize = 0x90;
        let mut bytes = vec![0_u8; LEN];
        // The Continue screen (`$0E`) and the menus it goes through before the map (`$03`: the party of the slot, to
        // confirm). The menus of a run are `$03` too (the Status screen): there the run's own block is live and the table
        // is not written.
        let continue_screen = wram
            .get(d::GAME_MODE as usize - 0x7E_0000)
            .is_some_and(|mode| matches!(mode & 0x7F, 0x0E | 0x03))
            && !crate::mods::state::block_live(wram);
        if continue_screen && let Some(sram) = sram {
            let mut count = 0;
            'slots: for slot in 0..ssd_save::SLOT_COUNT {
                let base = ssd_save::SLOT_BASES[slot];
                let Some(image) = sram.get(base..base + ssd_save::SLOT_LEN) else { continue };
                if image[ssd_save::MARK_OFFSET..][..ssd_save::MARK.len()] != ssd_save::MARK {
                    continue;
                }
                let at = ssd_save::CHECKSUM_OFFSET;
                let checksum = u16::from_le_bytes([image[at], image[at + 1]]);
                let Some(high) = self
                    .mods_sidecar
                    .entry_for(slot as u8, checksum)
                    .and_then(|state| state.high.as_deref())
                else {
                    continue;
                };
                let party = &image[ssd_save::IMAGE_LEN + PARTY_LIST..][..9];
                for (position, &id) in party.iter().enumerate() {
                    if id == 0xFF {
                        break;
                    }
                    let part = u16::from_le_bytes([high[2 * position], high[2 * position + 1]]);
                    let record = usize::from(id) * ssd_save::RECORD_LEN + 7;
                    if part == 0 || record + 3 > ssd_save::IMAGE_LEN {
                        continue;
                    }
                    if count == 8 {
                        break 'slots;
                    }
                    let entry = 4 + 5 * count;
                    bytes[entry..entry + 3].copy_from_slice(&image[record..record + 3]);
                    bytes[entry + 3..entry + 5].copy_from_slice(&part.to_le_bytes());
                    count += 1;
                }
            }
            if count > 0 {
                bytes[..4].copy_from_slice(b"SSDl");
            }
        }
        let at = (AT - 0x7E_0000) as usize;
        if wram.get(at..at + LEN) == Some(&bytes[..]) {
            return Vec::new();
        }
        vec![HostEvent::Wram { address: AT, bytes }]
    }

    /// The mod state of the save the bag is bound to. The markers are cleared first,"""),
])

# ---- 2026-12-15：五隻敵人陣形兩端（BG 繪製）的敵人被前排精靈遮住時不是 HD ----
# bg_fighters 只用「看得見的」BG1 像素組成姿勢再以像素雜湊找素材；前排敵人（精靈）蓋住後排敵人的一部分時，像素不完整 →
# 找不到素材 → 畫原圖（實機：洞窟／地球的 3 名士兵＋2 名大個子士兵（單位 $1C）陣形，大個子士兵是放大的原始像素）。
# 修正：由看得見的像素推回所在的 8x8 圖塊（字元位址、調色盤、翻轉），把這些圖塊的 64 點全部解碼組成姿勢；未被遮住時結果與原本相同。
edit("crates/ssd-hd/src/art.rs", [
("""            let x0 = members.iter().map(|at| at % width).min().unwrap_or(0);
            let x1 = members.iter().map(|at| at % width).max().unwrap_or(0) + 1;
            let y0 = members.iter().map(|at| at / width).min().unwrap_or(0);
            let y1 = members.iter().map(|at| at / width).max().unwrap_or(0) + 1;
            let (w, h) = (x1 - x0, y1 - y0);
            let mut arr = vec![0_u8; w * h];
            for &at in &members {
                let p = &self.pixels[at];
                let (col, row) = (usize::from(p.bg_pos & 7), usize::from(p.bg_pos >> 3 & 7));
                let base = usize::from(p.bg_char);
                let Some(data) = log.vram.get(base..base + 16) else { continue };
                let bit = 7 - col;
                let mut color = 0_u8;
                for plane in 0..2_usize {
                    let word = data[row + 8 * plane];
                    color |= u8::from((word >> bit) & 1 != 0) << (2 * plane);
                    color |= u8::from((word >> (bit + 8)) & 1 != 0) << (2 * plane + 1);
                }
                arr[(at / width - y0) * w + (at % width - x0)] = color;
            }""",
"""            // The characters the pixels are of, by the place of their top left in the frame: each is read whole, so the
            // pixels of the fighter that a sprite in front of him hides (a fighter of the front row) are in the pose too,
            // and the index finds the art of the whole fighter
            let colour_of = |data: &[u16], col: usize, row: usize| {
                let bit = 7 - col;
                let mut color = 0_u8;
                for plane in 0..2_usize {
                    let word = data[row + 8 * plane];
                    color |= u8::from((word >> bit) & 1 != 0) << (2 * plane);
                    color |= u8::from((word >> (bit + 8)) & 1 != 0) << (2 * plane + 1);
                }
                color
            };
            let mut cells: FxHashMap<(i32, i32), (usize, bool, bool)> = FxHashMap::default();
            for &at in &members {
                let p = &self.pixels[at];
                let (col, row) = (i32::from(p.bg_pos & 7), i32::from(p.bg_pos >> 3 & 7));
                let (x_flip, y_flip) = (p.bg_pos & 0x40 != 0, p.bg_pos & 0x80 != 0);
                let shown_col = if x_flip { 7 - col } else { col };
                let shown_row = if y_flip { 7 - row } else { row };
                let corner = ((at % width) as i32 - shown_col, (at / width) as i32 - shown_row);
                cells.entry(corner).or_insert((usize::from(p.bg_char), x_flip, y_flip));
            }
            // The characters a sprite in front hides whole (no pixel of theirs is seen): read from the tile map of the
            // BG the seen ones are of, on the characters' grid next to the seen ones, when the entry is of the same
            // palette and its character is not blank
            let palette = self.pixels[members[0]].bg_palette;
            let regs_at = |row: i32| {
                log.entries.iter().filter(|e| i32::from(e.scanline) <= row + 1).last().map(|e| &e.regs)
            };
            let char_of = |regs: &ssd_oracle::LineRegs, bg: usize, x: i32, y: i32| -> Option<(usize, bool, bool, u8)> {
                if regs.bg_large_tiles[bg] {
                    return None;
                }
                let line = (y + 1) as u16;
                let (mx, my) = ((x as u16).wrapping_add(regs.bg_h_scroll[bg]), line.wrapping_add(regs.bg_v_scroll[bg]));
                let entry = crate::bg::map_entry(&log.vram, regs, bg, mx, my);
                let address = usize::from(regs.bg_char_base[bg].wrapping_add((entry & 0x3FF).wrapping_mul(16)) & 0x7FFF);
                Some((address, entry & 0x4000 != 0, entry & 0x8000 != 0, ((entry >> 10) & 7) as u8))
            };
            // (the frame of a wide view is wider than the PPU's 256 pixels: the BG and the offset from the frame's x to the
            // PPU's are the ones whose tile map gives the characters of a few seen pixels)
            let samples: Vec<usize> = [0, members.len() / 3, members.len() * 2 / 3, members.len() - 1].map(|k| members[k]).to_vec();
            let fits = |bg: usize, off: i32| {
                samples.iter().all(|&at| {
                    let (x, y) = ((at % width) as i32, (at / width) as i32);
                    regs_at(y).and_then(|regs| char_of(regs, bg, x + off, y))
                        .is_some_and(|(address, ..)| address == usize::from(self.pixels[at].bg_char))
                })
            };
            let layer = (0..2_usize).find_map(|bg| (-320..=320).find(|&off| fits(bg, off)).map(|off| (bg, off)));
            if let Some((bg, off)) = layer {
                // (flood over the grid from the seen characters: the next ones, sides and corners, that are of the
                // palette, not blank and hidden whole by sprites, at most 64 pixels past the seen ones)
                let cx0 = cells.keys().map(|c| c.0).min().unwrap_or(0) - 64;
                let cx1 = cells.keys().map(|c| c.0).max().unwrap_or(0) + 64;
                let cy0 = cells.keys().map(|c| c.1).min().unwrap_or(0) - 64;
                let cy1 = cells.keys().map(|c| c.1).max().unwrap_or(0) + 64;
                let mut stack: Vec<(i32, i32)> = cells.keys().copied().collect();
                while let Some((x, y)) = stack.pop() {
                    for (dx, dy) in [(-8, 0), (8, 0), (0, -8), (0, 8), (-8, -8), (8, -8), (-8, 8), (8, 8)] {
                        let (cx, cy) = (x + dx, y + dy);
                        let inside = cx >= 0 && cy >= 0 && cx + 7 < width as i32 && cy + 7 < height as i32;
                        if !inside || cx < cx0 || cx > cx1 || cy < cy0 || cy > cy1 || cells.contains_key(&(cx, cy)) {
                            continue;
                        }
                        if let Some((address, x_flip, y_flip, entry_palette)) =
                            regs_at(cy).and_then(|regs| char_of(regs, bg, cx + off, cy))
                        {
                            let blank = log.vram.get(address..address + 16).is_none_or(|d| d.iter().all(|&w| w == 0));
                            // (only a character a sprite hides whole: each of its pixels is under an object the frame shows)
                            let hidden = !blank
                                && log.vram.get(address..address + 16).is_some_and(|data| {
                                    (0..8_i32).all(|sy| {
                                        (0..8_i32).all(|sx| {
                                            let col = (if x_flip { 7 - sx } else { sx }) as usize;
                                            let row = (if y_flip { 7 - sy } else { sy }) as usize;
                                            colour_of(data, col, row) == 0
                                                || self.pixels[(cy + sy) as usize * width + (cx + sx) as usize].oam
                                                    != crate::NO_OBJECT
                                        })
                                    })
                                });
                            if entry_palette == palette && hidden {
                                cells.insert((cx, cy), (address, x_flip, y_flip));
                                stack.push((cx, cy));
                            }
                        }
                    }
                }
            }
            // (a fighter a sprite cuts in two pieces is one pose: the piece found after is left out)
            if cells.keys().any(|c| claimed.contains(c)) {
                continue;
            }
            claimed.extend(cells.keys().copied());
            let mut dots: Vec<(usize, usize, u8)> = Vec::new();
            for (&(cx, cy), &(base, x_flip, y_flip)) in &cells {
                let Some(data) = log.vram.get(base..base + 16) else { continue };
                for sy in 0..8_i32 {
                    for sx in 0..8_i32 {
                        let (fx, fy) = (cx + sx, cy + sy);
                        if fx < 0 || fy < 0 || fx >= width as i32 || fy >= height as i32 {
                            continue;
                        }
                        let col = (if x_flip { 7 - sx } else { sx }) as usize;
                        let row = (if y_flip { 7 - sy } else { sy }) as usize;
                        let color = colour_of(data, col, row);
                        if color != 0 {
                            dots.push((fx as usize, fy as usize, color));
                        }
                    }
                }
            }
            if dots.is_empty() {
                continue;
            }
            let x0 = dots.iter().map(|d| d.0).min().unwrap_or(0);
            let x1 = dots.iter().map(|d| d.0).max().unwrap_or(0) + 1;
            let y0 = dots.iter().map(|d| d.1).min().unwrap_or(0);
            let y1 = dots.iter().map(|d| d.1).max().unwrap_or(0) + 1;
            let (w, h) = (x1 - x0, y1 - y0);
            let mut arr = vec![0_u8; w * h];
            for &(x, y, color) in &dots {
                arr[(y - y0) * w + (x - x0)] = color;
            }"""),
])
edit("crates/ssd-hd/src/art.rs", [
("""        let mut out = Vec::new();
        for members in groups {
            if members.len() < 40 {""",
"""        let mut out = Vec::new();
        let mut claimed: rustc_hash::FxHashSet<(i32, i32)> = rustc_hash::FxHashSet::default();
        for members in groups {
            if members.len() < 40 {"""),
])

# ---- 2026-12-16：超賽達爾（我方達爾變身後）的頭像用 HD 金髮圖（使用者決定：素材包達爾黑髮改金色）----
# T60 的 21:8140（$7E:FAF8=$A5 且頭像組是 16:8A9B 時）把解壓後的頭像組換成 21:8200 的金髮圖塊（0x400 位元組，色號重排），
# 美術包認不得這組圖塊 → 退回像素圖。開美術包時若 ROM 有這段換圖程式、資料目錄 art-override\faces\ 有
# face-8A9B-1-ssj.png，就把 21:8200 登記成頭像資產（鍵值照 ROM 圖塊算），圖片沿用 face-8A9B-1 的格位、改用這張金髮圖。
edit("crates/ssd-hd/src/pack.rs", [
("""/// Where the pack lists its own pose variants.""",
"""/// T60 (`21:8140`): while Vegeta is a Super Saiyan (`$7E:FAF8` = `$A5`) the face set `16:8A9B` is replaced by the 32 tiles
/// at `21:8200`, his face with gold hair in other colour indices: the pack has no art for them. The bus address of those
/// tiles, the asset of the original set and the picture of it they show, and the start of the hack's code.
const GOLD_VEGETA_FACE: (u32, &str, &str) = (0x21_8200, "portrait/16:8A9B/4bpp", "face-8A9B-1");
const GOLD_VEGETA_LOADER: (u32, &[u8]) =
    (0x21_8140, &[0x22, 0x8C, 0xC6, 0x00, 0x08, 0x8B, 0xE2, 0x20, 0xC2, 0x10, 0xAF, 0xF8, 0xFA, 0x7E]);
/// The folder of [`ART_OVERRIDE`] with the art of those tiles, and its file: the pack's `face-8A9B-1` with the hair gold.
pub const GOLD_VEGETA_DIR: &str = "faces";
pub const GOLD_VEGETA_ART: &str = "face-8A9B-1-ssj.png";

impl Pack {
    /// The pack with the gold-haired face set of [`GOLD_VEGETA_FACE`] bound to the art `dir`/[`GOLD_VEGETA_DIR`]/
    /// [`GOLD_VEGETA_ART`] (`dir` is [`ART_OVERRIDE`]), in the cells of the original's picture, when `rom` has the hack's
    /// code and the art is there; as it was otherwise.
    #[must_use]
    pub fn with_gold_vegeta_face(mut self, rom: &[u8], dir: &Path) -> Self {
        let offset = |bus: u32| (((bus >> 16) & 0x7F) as usize) * 0x8000 + (bus as usize & 0x7FFF);
        let (loader, code) = GOLD_VEGETA_LOADER;
        if rom.get(offset(loader)..offset(loader) + code.len()) != Some(code) {
            return self;
        }
        let art = dir.join(GOLD_VEGETA_DIR).join(GOLD_VEGETA_ART);
        if !art.is_file() {
            log::warn!("HD art: {} is missing, Super Vegeta's face keeps the game's pixels", art.display());
            return self;
        }
        let art = std::path::absolute(&art).unwrap_or(art).to_string_lossy().into_owned();
        let (bus, original, name) = GOLD_VEGETA_FACE;
        let Some(bytes) = rom.get(offset(bus)..offset(bus) + 0x400) else { return self };
        let mut assets = self.index.assets().to_vec();
        let Some(source) = assets.iter().find(|asset| asset.id == original).cloned() else { return self };
        let id = format!("portrait/{:02X}:{:04X}/4bpp", bus >> 16, bus & 0xFFFF);
        let shown: Vec<_> = self
            .art
            .pictures()
            .iter()
            .filter(|picture| picture.asset == original && picture.name == name)
            .map(|picture| crate::art_index::Picture {
                asset: id.clone(),
                name: format!("{name}-ssj"),
                art: art.clone(),
                ..picture.clone()
            })
            .collect();
        if shown.is_empty() {
            return self;
        }
        let keys = bytes
            .chunks_exact(32)
            .map(|tile| {
                let words: Vec<u16> = tile.chunks_exact(2).map(|word| u16::from_le_bytes([word[0], word[1]])).collect();
                word_key(&words)
            })
            .collect();
        let mut pictures = self.art.pictures().to_vec();
        pictures.extend(shown);
        assets.push(Asset { id: id.clone(), keys, ..source });
        log::info!("HD art: the gold-haired face set {id} takes {art}");
        self.index = Index::new(assets);
        self.art = crate::art_index::ArtIndex::new(pictures, self.art.objects().to_vec());
        self
    }
}

/// Where the pack lists its own pose variants."""),
])
edit("crates/ssd-app/src/hd_art.rs", [
("""                .with_remapped_faces(rom)
        });""",
 """                .with_remapped_faces(rom)
                .with_gold_vegeta_face(rom, &overrides)
        });"""),
])
edit("launcher/src/main.rs", [
("""            || [ART_SUPER_VEGETA, ART_GOKU, ART_ENDING_GOKU, ART_VARIANTS, ART_SSJ_LIGHTNING, ART_SUPER_GOHAN].iter().any(|folder| {""",
 """            || [ART_SUPER_VEGETA, ART_GOKU, ART_ENDING_GOKU, ART_VARIANTS, ART_SSJ_LIGHTNING, ART_SUPER_GOHAN, "faces"].iter().any(|folder| {"""),
])

# ---- 2026-12-16 診斷（SSD_POSE_DIAG）：每幀列出畫上 HD 圖的姿勢（圖名、來源、是否鏡像、位置大小）；只在設了環境變數時輸出 ----
edit("crates/ssd-hd/src/art.rs", [
("        // The art of the layers draws under a fighter drawn as BG tiles that the art draws\n",
 "        // (diagnostics, `SSD_POSE_DIAG`: each pose drawn from art, its art, how it was found, whether mirrored)\n"
 "        {\n"
 "            static DIAG: std::sync::OnceLock<bool> = std::sync::OnceLock::new();\n"
 "            if *DIAG.get_or_init(|| std::env::var_os(\"SSD_POSE_DIAG\").is_some()) {\n"
 "                let line: Vec<String> = matches\n"
 "                    .iter()\n"
 "                    .filter(|(_, at)| *at != SHADOW)\n"
 "                    .map(|(pose, at)| {\n"
 "                        format!(\n"
 "                            \"{}{} {:?} at {:?} {}x{} key {:016x}\",\n"
 "                            self.pack.art.objects()[real(*at)].id,\n"
 "                            if *at & MIRROR != 0 { \" (mirrored)\" } else { \"\" },\n"
 "                            pose.source,\n"
 "                            pose.org,\n"
 "                            pose.w,\n"
 "                            pose.h,\n"
 "                            pose.key\n"
 "                        )\n"
 "                    })\n"
 "                    .collect();\n"
 "                if !line.is_empty() {\n"
 "                    log::info!(\"pose diag: {}\", line.join(\" | \"));\n"
 "                }\n"
 "            }\n"
 "        }\n"
 "        // The art of the layers draws under a fighter drawn as BG tiles that the art draws\n"),
])

# ---- 2026-12-16：能力頁 7 招以上改兩欄（8 招時單欄列距只剩 13 px，比 16 px 的字小，名稱上下重疊）----
# 原本一律單欄，列距 =（618−526）÷（招數−1），7 招 15 px、8 招 13 px 都小於字高。
# 7 招以上改左右兩欄（先填左欄），每欄最多 4 列、列距 30 px；字級 18（8 個中文字 144 px，放得進 146 px 的名稱欄）。6 招以下維持原樣。
edit("crates/ssd-menus/src/screens/status.rs", [
("""fn techniques(list: &mut DrawList, techniques: &[Technique]) {
    const FIRST: f32 = 526.0;
    const LAST: f32 = 618.0;
""",
"""fn techniques(list: &mut DrawList, techniques: &[Technique]) {
    const FIRST: f32 = 526.0;
    const LAST: f32 = 618.0;
    if techniques.len() >= 7 {
        // Two columns, the left one filled first: each name ends before its own cost.
        const SIZE: f32 = 18.0;
        let rows = techniques.len().div_ceil(2);
        let pitch = ((LAST - FIRST) / (rows.saturating_sub(1).max(1)) as f32).min(42.0);
        for (i, technique) in techniques.iter().enumerate() {
            let (column, row) = (i / rows, i % rows);
            let y = FIRST + pitch * row as f32;
            let (x, right) = if column == 0 { (724.0, 892.0) } else { (910.0, FIGURES_RIGHT) };
            list.text(x, y, &technique.name, SIZE, palette::BLACK, Align::Left);
            let cost = technique.cost.to_string();
            list.text(right, y, &cost, SIZE, palette::BLACK, Align::Right);
        }
        return;
    }
"""),
])

# ---- 2026-12-16：地圖上相鄰站立的人物拆開配對（基紐特戰隊登場後在地圖排成一列，HD 圖沒套上）----
# 地圖精靈依「同調色盤、方框相距 2 px 內」分群；特戰隊幾人共用調色盤 2、肩並肩站，四個人被併成一群（79 px 寬），
# 素材包沒有這種合體圖，refine_field 原本只會試著拿掉 1～2 個精靈，整群退回像素圖。實機 SSD_POSE_DIAG 量到：
# 依像素 8 向連通拆開後，基紐（15x23）與吉斯（15x19）各自與素材包 field-frieza-force 的鍵值完全相同。
# 修法：沒有美術的地圖群，若依像素連通可拆成 2 塊以上、且至少一塊有美術，就換成拆開後的各塊（沒美術的塊照舊畫像素）。
edit("crates/ssd-hd/src/art/poses.rs", [
("""    let mut out: Vec<Pose> =
        found.into_iter().enumerate().filter(|(n, _)| !dropped[*n]).map(|(_, p)| p).collect();
    out.extend(added);
    out
}
""",
"""    // Figures that stand side by side: one group of several figures of one palette (the Ginyu squad
    // in a row) is split where its pixels do not touch, when one of the pieces has art
    for &a in &bare {
        if dropped[a] {
            continue;
        }
        let members = of_mask(found[a].sprites);
        if members.len() < 2 {
            continue;
        }
        let pieces = pixel_components(&members);
        if pieces.len() < 2 {
            continue;
        }
        let poses: Vec<Pose> = pieces
            .iter()
            .filter_map(|piece| {
                let part: Vec<&Sprite> = piece.iter().map(|&i| members[i]).collect();
                field_pose(&part, log, view, LEFTOVER_MIN)
            })
            .collect();
        if poses.iter().any(|pose| has_art(pose)) {
            dropped[a] = true;
            added.extend(poses);
        }
    }
    let mut out: Vec<Pose> =
        found.into_iter().enumerate().filter(|(n, _)| !dropped[*n]).map(|(_, p)| p).collect();
    out.extend(added);
    out
}

/// The sets of `sprites` whose opaque pixels touch (one pixel apart, diagonals too), as lists of
/// indexes into `sprites`: the figures of a group of several that stand side by side.
fn pixel_components(sprites: &[&Sprite]) -> Vec<Vec<usize>> {
    fn find(parent: &mut [usize], mut i: usize) -> usize {
        while parent[i] != i {
            parent[i] = parent[parent[i]];
            i = parent[i];
        }
        i
    }
    let opaque: Vec<std::collections::HashSet<(i32, i32)>> = sprites
        .iter()
        .map(|s| {
            let mut set = std::collections::HashSet::new();
            for row in 0..s.h {
                for col in 0..s.w {
                    if s.pix.get(row * s.w + col).copied().unwrap_or(0) != 0 {
                        set.insert((s.x + col as i32, s.y + row as i32));
                    }
                }
            }
            set
        })
        .collect();
    let n = sprites.len();
    let mut parent: Vec<usize> = (0..n).collect();
    for i in 0..n {
        for j in i + 1..n {
            let (a, b) = (sprites[i], sprites[j]);
            if a.x - 1 > b.x + b.w as i32
                || b.x - 1 > a.x + a.w as i32
                || a.y - 1 > b.y + b.h as i32
                || b.y - 1 > a.y + a.h as i32
            {
                continue;
            }
            let touch = opaque[i].iter().any(|&(x, y)| {
                (-1..=1).any(|dx| (-1..=1).any(|dy| opaque[j].contains(&(x + dx, y + dy))))
            });
            if touch {
                let (ri, rj) = (find(&mut parent, i), find(&mut parent, j));
                parent[ri] = rj;
            }
        }
    }
    let mut groups: Vec<(usize, Vec<usize>)> = Vec::new();
    for i in 0..n {
        let root = find(&mut parent, i);
        match groups.iter_mut().find(|(r, _)| *r == root) {
            Some((_, group)) => group.push(i),
            None => groups.push((root, vec![i])),
        }
    }
    groups.into_iter().map(|(_, group)| group).filter(|g| !g.is_empty()).collect()
}
"""),
])

# ---- 2026-12-18：條紋淡入的片段不再畫成超賽悟空（我方基紐換悟空身體出場時短暫金髮）----
# holding() 的快取只用姿勢鍵值（調色盤索引排列），悟空與超賽悟空排列相同、只差調色盤：同一次遊戲中先出現過超賽悟空
# 淡入，之後黑髮悟空（含換身基紐）同樣條紋的片段就取到超賽美術，整個人畫成金髮。快取鍵改為「姿勢鍵值＋該幀調色盤」；
# 另外片段（條紋、被螢幕邊緣切到）若頭髮不是超賽的顏色，就不准由超賽悟空的美術承接（照遊戲原圖畫，與其他角色淡入相同）。
edit("crates/ssd-hd/src/art.rs", [
("""        let found = match self.partials.get(&pose.key) {
            Some(found) => *found,
            None => {
                let found = partial::containing_either(&self.pack.art, row, pose);
                if self.partials.len() >= PARTIAL_CACHE {
                    self.partials.clear();
                }
                self.partials.insert(pose.key, found);""",
"""        // (the colours are part of the key: Goku's and Super Saiyan Goku's poses have the same pixels, and a piece of one
        // that was held by the other's art must not be so for the other's colours, 2026-12-18)
        let cache_key = row.iter().flatten().fold(pose.key ^ 0xCBF2_9CE4_8422_2325, |hash, &byte| {
            (hash ^ u64::from(byte)).wrapping_mul(0x0100_0000_01B3)
        });
        let found = match self.partials.get(&cache_key) {
            Some(found) => *found,
            None => {
                let found = partial::containing_either(&self.pack.art, row, pose);
                if self.partials.len() >= PARTIAL_CACHE {
                    self.partials.clear();
                }
                self.partials.insert(cache_key, found);"""),
("""            let held_wrong = !shaped && !partial::draws(palette, &rows[n], pose);""",
"""            // (a piece held by Super Saiyan Goku's art where the hair is not his: Ginyu in Goku's body fading in, 2026-12-18)
            let held_wrong = !shaped
                && (!partial::draws(palette, &rows[n], pose)
                    || (self.unit_of(at).contains(SUPER_SAIYAN_GOKU_MARK) && !self.super_saiyan_hair(&rows[n])));"""),
])

# ---- 2026-12-18：被螢幕邊緣切到的片段，承接的美術在畫面內不可多出像素（追蹤氣圓斬從左緣飛入時閃一格黑白色塊）----
# 片段（不是條紋）若由一張大美術「包住」：該美術在片段所在的欄（片段的上下方）或所在的列（片段的左右方）多出的像素，
# 有一個以上方向，就表示美術會畫到畫面內遊戲根本沒畫的地方（光盤被 field-fg-f440b14037 等大圖承接，畫成黑白人形）。
# 真正被單一邊緣切到的片段，多出的部分只會在那一邊。
edit("crates/ssd-hd/src/art.rs", [
("""        if stripy_permille(pose) < STRIPY_PARTIAL {
            let shown = pose.arr.iter().filter(|&&c| c != 0).count() as u32;
            if shown * 100 < object.opaque() * CUT_MIN_SHARE {
                return None;
            }
        }""",
"""        if stripy_permille(pose) < STRIPY_PARTIAL {
            let shown = pose.arr.iter().filter(|&&c| c != 0).count() as u32;
            if shown * 100 < object.opaque() * CUT_MIN_SHARE {
                return None;
            }
            // (the art beside the piece, in its columns or in its rows: only the side the screen's edge hides may have
            // any, 2026-12-18)
            let (ow, oh) = (usize::from(object.width), usize::from(object.height));
            let (px, py) = (dx.max(0) as usize, dy.max(0) as usize);
            let (pr, pb) = ((px + pose.w).min(ow), (py + pose.h).min(oh));
            let count = |xs: std::ops::Range<usize>, ys: std::ops::Range<usize>| {
                ys.flat_map(|y| xs.clone().map(move |x| (x, y)))
                    .filter(|&(x, y)| object.opaque_at(if mirrored { ow - 1 - x } else { x }, y))
                    .count()
            };
            let sides = [count(0..px, py..pb), count(pr..ow, py..pb), count(px..pr, 0..py), count(px..pr, pb..oh)];
            if sides.iter().filter(|&&n| n > 2).count() > 1 {
                return None;
            }
        }"""),
])

# ---- 2026-12-18：art-override\\krillin\\ — 克林新姿勢（追蹤氣圓斬的朝右特寫，ROM 姿勢組 5 第 0x1F 號）的 HD 圖 ----
# key-<key>.png＋key-<key>.pose：與 super-vegeta 的 keyed 圖相同格式，但不限顏色（id 無後綴，依鍵值精確比對），
# 調色盤取克林美術（特寫 gallery-party-krillin-u10-018 優先）。
edit("crates/ssd-hd/src/pack.rs", [
("""pub const NORMAL_GOKU_DIR: &str = "goku";""",
 """pub const NORMAL_GOKU_DIR: &str = "goku";
/// The folder in [`ART_OVERRIDE`] of Krillin's poses the ROM adds (`key-<key>.png` with `key-<key>.pose`, drawn by key in
/// any colours, the palette Krillin's art's).
pub const KRILLIN_DIR: &str = "krillin";"""),
("""        self.normal_goku_override(&dir.join(NORMAL_GOKU_DIR), &mut found);
        self.ending_goku_override(""",
 """        self.normal_goku_override(&dir.join(NORMAL_GOKU_DIR), &mut found);
        self.krillin_override(&dir.join(KRILLIN_DIR), &mut found);
        self.ending_goku_override("""),
("""    /// The pictures of `dir` (the [`NORMAL_GOKU_DIR`] of [`ART_OVERRIDE`], patch 0051) added to `found`: the pack has only""",
 """    /// The keyed pictures of `dir` ([`KRILLIN_DIR`]) added to `found`: poses of their key in Krillin's colours (the close-up's
    /// first), found by key only (their silhouette is empty), drawn in any colours.
    fn krillin_override(&self, dir: &Path, found: &mut ArtOverride) {
        let mut palettes: Vec<(bool, Palette)> = found
            .objects
            .iter()
            .filter(|object| {
                object.id.contains("krillin") && object.palette.mask != 0 && !object.override_only()
            })
            .map(|object| (object.id != "gallery-party-krillin-u10-018", object.palette))
            .collect();
        palettes.sort_by_key(|&(other, _)| other);
        let added = OnlyFor {
            folder: KRILLIN_DIR,
            suffix: "",
            whose: "Krillin",
            hair: 0,
            effect: None,
            palettes: palettes.into_iter().map(|(_, palette)| palette).collect(),
            keyed: true,
        };
        Self::add_keyed_poses(dir, &added, found);
    }

    /// The pictures of `dir` (the [`NORMAL_GOKU_DIR`] of [`ART_OVERRIDE`], patch 0051) added to `found`: the pack has only"""),
])
edit("launcher/src/main.rs", [
("""            || [ART_SUPER_VEGETA, ART_GOKU, ART_ENDING_GOKU, ART_VARIANTS, ART_SSJ_LIGHTNING, ART_SUPER_GOHAN, "faces"].iter().any(|folder| {""",
 """            || [ART_SUPER_VEGETA, ART_GOKU, ART_ENDING_GOKU, ART_VARIANTS, ART_SSJ_LIGHTNING, ART_SUPER_GOHAN, "faces", "krillin"].iter().any(|folder| {"""),
("""    let keyed_pose = |file: &str| {
        file.strip_prefix(ART_SUPER_VEGETA)
            .and_then(|rest| rest.strip_prefix('/'))""",
 """    let keyed_pose = |file: &str| {
        file.strip_prefix(ART_SUPER_VEGETA)
            .or_else(|| file.strip_prefix("krillin"))
            .and_then(|rest| rest.strip_prefix('/'))"""),
])

# ---- 2026-12-18：超賽變身光環特寫，頭髮是超賽顏色就畫超賽悟空（我方基紐換悟空身體、用過界王拳再超賽變身時光環裡黑髮）----
# unit_for() 在隊伍沒有 $3B（正式超賽悟空）時只看調色盤遠近；T60 的「超賽變身」招式（單位 3A／3C）光環特寫的姿勢
# battle-goku-903／battle-goku-ssj-903 比較結果不是「超賽較近」，就畫成黑髮悟空。頭髮（14、15）與超賽悟空美術完全相同時，
# 一定是超賽：普通悟空是黑髮、界王拳是紅髮，都不會相同，所以不影響其他場面。
edit("crates/ssd-hd/src/art.rs", [
("""                // Without `$3B` only colours strictly nearer the Super Saiyan art's make him one
                colours == Some(std::cmp::Ordering::Greater)""",
"""                // Without `$3B` only colours strictly nearer the Super Saiyan art's make him one, or his hair in the Super
                // Saiyan's colours (the transformation of the move, units $3A and $3C, 2026-12-18)
                colours == Some(std::cmp::Ordering::Greater) || self.super_saiyan_hair(row) || {
                    // (or both hair colours yellow, as the aura close-up of the move draws them: `$03FF` twice; the pack has
                    // Super Saiyan art of that pose, `battle-goku-ssj-900`, 2026-12-18)
                    let yellow = |c: [u8; 3]| c[0] >= 0xC0 && c[1] >= 0xC0 && c[2] < 0x60;
                    yellow(row[14]) && yellow(row[15])
                }"""),
])

# ---- 2026-12-18（三）：光環特寫的姿勢素材包其實有超賽版（battle-goku-ssj-900，與 battle-goku-903 同一鍵值）；
#      unit_for() 改為頭髮兩格都是黃色也選超賽悟空。下面（二）的規則只在沒有超賽版時作用，保留。
# ---- 2026-12-18（二）：超賽變身光環特寫，素材包沒有超賽版的姿勢就保留遊戲原圖（金髮），不畫黑髮悟空 ----
# 光環特寫的姿勢（雙手高舉，battle-goku-903）素材包只有普通悟空的圖，沒有超賽版；上一段 unit_for() 的修正因此用不到。
# 這張圖的頭髮是描邊的黑色，換色也變不成金色，所以頭髮（14、15）是超賽顏色或兩格都是黃色（光環特寫實測 $03FF、$03FF），
# 素材包又沒有超賽版時，保留遊戲的原圖。
# 只在頭髮是超賽顏色時作用：普通悟空（黑髮）、界王拳（紅髮）不受影響；有超賽版姿勢的照舊由 unit_for() 選超賽圖。
edit("crates/ssd-hd/src/art.rs", [
("""        if self.normal_goku_in_super_saiyan_art(pose, at, row) {
            return false;
        }""",
"""        if self.normal_goku_in_super_saiyan_art(pose, at, row) {
            return false;
        }
        // Goku's normal art, whose hair is the black of its outline, for a pose the pack has no Super Saiyan art for, in a
        // frame that colours his hair gold: the Super Saiyan's colours, or both hair colours (14, 15) yellow as in the aura
        // close-up of the move (units $3A and $3C, `$03FF` twice, 2026-12-18): the pose keeps the game's sprite, gold,
        // instead of a black-haired Goku. The normal Goku's hair is black and the Kaioken's red, never yellow.
        let yellow = |c: [u8; 3]| c[0] >= 0xC0 && c[1] >= 0xC0 && c[2] < 0x60;
        if self.super_saiyan_hair(row) || (yellow(row[14]) && yellow(row[15])) {
            let unit = self.unit_of(at);
            if unit.contains(GOKU_MARK)
                && !unit.contains(SUPER_SAIYAN_GOKU_MARK)
                && !(object.palette.mask & GOKU_HAIR == GOKU_HAIR && !recolour::merges(&object.palette, row))
                && !self
                    .candidates(pose)
                    .iter()
                    .any(|&(at, _)| self.unit_of(at).contains(SUPER_SAIYAN_GOKU_MARK))
            {
                return false;
            }
        }"""),
])

# ---- 2026-12-19：超賽悟飯魔閃光推掌，905 也畫在特效前 ----
# 上游只對 super-gohan\battle-gohan-909 開「圖畫在遊戲特效前」（光球精靈、光束白色 BG 格子），
# 但這套 ROM 的魔閃光聚氣與推掌都配對到 battle-gohan-905（super-gohan\909 染紅實測整段沒出現）；
# 905 的圖手比遊戲原圖長，被光束白格切成 L 形方塊。只在單位 3F（Condition::SuperSaiyanGohan）的 super-gohan 圖作用，
# 普通悟飯（09）照舊。
edit("crates/ssd-hd/src/art.rs", [
("""                    && self.pack.art.objects()[real(*at)].id == SUPER_GOHAN_PUSH;""",
 """                    && [SUPER_GOHAN_PUSH, "battle-gohan-905"]
                        .contains(&self.pack.art.objects()[real(*at)].id.as_str());"""),
])
