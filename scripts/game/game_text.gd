extends RefCounted
## Godot translates each control's original text when the locale changes.
## Keep stored match data, action keys and score records language-independent.

const LOCALES := ["en", "zh_CN", "zh_TW"]
const LANGUAGES := ["English", "简体中文", "繁體中文"]
const PLAYERS := ["You", "Ah Chun", "Uncle Man", "Mrs Lam"]

# English source string -> Simplified Chinese, Traditional Chinese.
const TEXT := {
	"Preparing the table": ["正在准备牌桌", "正在準備牌桌"],
	"Table ready": ["牌桌已就绪", "牌桌已就緒"],
	"Could not prepare the table.": ["牌桌加载失败。", "牌桌載入失敗。"],
	"Try again": ["重试", "重試"],
	"148 tiles. Expose flowers, seasons and animals beside your seat and draw from the back until you get a playable tile. The last 15 tiles stay in the wall.": ["共148张。花牌、季节牌和动物牌自动亮出，从牌尾补牌，直到摸到普通牌。牌墙保留最后15张。", "共148張。花牌、季節牌和動物牌自動亮出，從牌尾補牌，直到摸到普通牌。牌牆保留最後15張。"],
	"East 1 · Plum / Spring     South 2 · Orchid / Summer     West 3 · Chrysanthemum / Autumn     North 4 · Bamboo / Winter": ["东1 梅、春　南2 兰、夏　西3 菊、秋　北4 竹、冬", "東1 梅、春　南2 蘭、夏　西3 菊、秋　北4 竹、冬"],
	"Your matching flower and season earn 1 tai each. Cat, mouse, rooster and centipede earn 1 each. Collect all four in any group for 1 extra tai. Bonuses count only when you win.": ["正花、正季各1台。猫、鼠、鸡、蜈蚣各1台。花、季或动物集齐一组四张，另加1台。只在和牌时结算。", "正花、正季各1台。貓、鼠、雞、蜈蚣各1台。花、季或動物集齊一組四張，另加1台。只在和牌時結算。"],
	"House rules · 1 tai to win, capped at 5. Base payment starts at 1 and doubles per extra tai. The discarder pays double, others pay the base. On self-draw everyone pays double. A winning dealer stays on.": ["本桌规则：1台起和，5台封顶。底分从1分起，每加1台翻倍。放铳者付双倍，另两家各付底分。自摸三家付双倍。庄家和牌连庄。", "本桌規則：1台起和，5台封頂。底分從1分起，每加1台翻倍。放銃者付雙倍，另兩家各付底分。自摸三家付雙倍。莊家和牌連莊。"],
	"All runs with a non-scoring pair require a multiple wait or self-draw. With no bonuses this earns 4 tai, otherwise 1. Seat and round winds can both score. A win on a replacement earns 1 tai.": ["平和须四顺子、非番牌作将，多面听或自摸。无花无动物4台，有花或动物1台。门风和圈风可叠加。补花或补杠后和牌加1台。", "平和須四順子、非番牌作將，多面聽或自摸。無花無動物4台，有花或動物1台。門風和圈風可疊加。補花或補槓後和牌加1台。"],
	"Singapore · Zung Jung": ["新加坡麻将 · 中庸麻将", "新加坡麻將 · 中庸麻將"],
	"Singapore Mahjong": ["新加坡麻将", "新加坡麻將"],
	"Continue Singapore": ["继续新加坡麻将", "繼續新加坡麻將"],
	"Continue Zung Jung": ["继续中庸麻将", "繼續中庸麻將"],
	"148 tiles · Flowers, seasons and animals": ["148张 · 花牌、季节牌和动物牌", "148張 · 花牌、季節牌和動物牌"],
	"136 tiles · No flowers": ["136张 · 无花牌", "136張 · 無花牌"],
	"Replaces only this mode’s saved match.": ["仅覆盖此玩法的存档。", "僅覆蓋此玩法的存檔。"],
	"tai (limit)": ["台（封顶）", "台（封頂）"],
	"tai": ["台", "台"],
	"Self-draw · Everyone pays double.": ["自摸，三家各付双倍。", "自摸，三家各付雙倍。"],
	"The discarder pays double. Others pay the base.": ["放铳者付双倍，另两家各付底分。", "放銃者付雙倍，另兩家各付底分。"],
	"Replace": ["补花", "補花"],
	"Best hand · %s, %d tai": ["最佳牌型 · %s，%d台", "最佳牌型 · %s，%d台"],
	"Plum": ["梅", "梅"],
	"Orchid": ["兰", "蘭"],
	"Chrysanthemum": ["菊", "菊"],
	"Bamboo plant": ["竹", "竹"],
	"Spring": ["春", "春"],
	"Summer": ["夏", "夏"],
	"Autumn": ["秋", "秋"],
	"Winter": ["冬", "冬"],
	"Cat": ["猫", "貓"],
	"Mouse": ["鼠", "鼠"],
	"Rooster": ["鸡", "雞"],
	"Centipede": ["蜈蚣", "蜈蚣"],
	"Jade Table": ["玉桌麻将", "玉桌麻將"],
	"K O W L O O N    •    1 9 7 6": ["九 龙    •    1 9 7 6", "九 龍    •    1 9 7 6"],
	"Zung Jung Mahjong": ["中庸麻将", "中庸麻將"],
	"Continue match": ["继续对局", "繼續對局"],
	"New match": ["新对局", "新對局"],
	"Rules": ["玩法", "玩法"],
	"Statistics": ["战绩", "戰績"],
	"Settings": ["设置", "設定"],
	"Back": ["返回", "返回"],
	"Close": ["关闭", "關閉"],
	"Game menu": ["游戏菜单", "遊戲選單"],
	"Opponents": ["对手难度", "對手難度"],
	"Easy": ["简单", "簡單"],
	"Normal": ["普通", "普通"],
	"Expert": ["高手", "高手"],
	"Relaxed opponents, with discard suggestions": ["对手较轻松，提供出牌建议", "對手較輕鬆，提供出牌建議"],
	"Builds efficiently and plays safe when threatened": ["对手擅长做牌，遇到危险时会防守", "對手擅長做牌，遇到危險時會防守"],
	"Weighs odds, hand value and your discards": ["对手会权衡胜算、牌型分值和你的弃牌", "對手會權衡勝算、牌型分值和你的棄牌"],
	"Length": ["对局长度", "對局長度"],
	"One round, 4 hands": ["一圈 · 4 局", "一圈 · 4 局"],
	"Full match, 16 hands": ["全场 · 16 局", "全場 · 16 局"],
	"Sit down": ["入座开局", "入座開局"],
	"Starting a new match replaces your saved one.": ["开始新对局将覆盖已保存的进度。", "開始新對局將覆蓋已儲存的進度。"],
	"Language": ["语言", "語言"],
	"Sound effects": ["音效", "音效"],
	"Music": ["音乐", "音樂"],
	"Haptics": ["振动反馈", "震動回饋"],
	"Faster play": ["快速模式", "快速模式"],
	"Shortens animations and thinking time": ["缩短动画和对手思考时间", "縮短動畫和對手思考時間"],
	"Reduce motion": ["减少动态效果", "減少動態效果"],
	"Removes the shuffle, arcs and pulsing": ["跳过洗牌和掷骰动画，关闭抛物线和闪烁效果", "略過洗牌和擲骰動畫，關閉拋物線和閃爍效果"],
	"Discard suggestions": ["出牌建议", "出牌建議"],
	"Shown on Easy": ["仅限简单难度", "僅限簡單難度"],
	"On": ["开", "開"],
	"Off": ["关", "關"],
	"Paused": ["已暂停", "已暫停"],
	"Resume": ["继续游戏", "繼續遊戲"],
	"Save and leave": ["保存并退出", "儲存並離開"],
	"Match not saved. Tap to retry": ["保存失败，点此重试", "儲存失敗，點此重試"],
	"Match not saved. Retry saving": ["对局未保存，重新保存", "對局未儲存，重新儲存"],
	"Save failed. Retry and leave": ["保存失败，重试并退出", "儲存失敗，重試並離開"],
	"Finish a hand and your record starts here.": ["打完第一局后，就能在这里查看战绩。", "打完第一局後，就能在這裡查看戰績。"],
	"Hands played": ["已打局数", "已打局數"],
	"Hands won": ["和牌率", "和牌率"],
	"Average win": ["平均和牌分", "平均和牌分"],
	"Wins by self-draw": ["自摸占比", "自摸佔比"],
	"Matches": ["对局数", "對局數"],
	"First places": ["第一名次数", "第一名次數"],
	"Paid for a win": ["放铳率", "放銃率"],
	"Best hand": ["最高分", "最高分"],
	"Best hand: %s, %d points": ["最佳牌型　%s，%d 分", "最佳牌型　%s，%d 分"],
	"Match history": ["对局记录", "對局紀錄"],
	"%d hands": ["%d 局", "%d 局"],
	"1st": ["第一名", "第一名"],
	"2nd": ["第二名", "第二名"],
	"3rd": ["第三名", "第三名"],
	"4th": ["第四名", "第四名"],
	"How to play": ["玩法说明", "玩法說明"],
	"Scoring patterns": ["计分牌型", "計分牌型"],
	"Your hand": ["你的手牌", "你的手牌"],
	"You": ["你", "你"],
	"Ah Chun": ["阿春", "阿春"],
	"Uncle Man": ["文叔", "文叔"],
	"Mrs Lam": ["林太", "林太"],
	"East": ["东", "東"],
	"South": ["南", "南"],
	"West": ["西", "西"],
	"North": ["北", "北"],
	"%s  %d/%d": ["%s圈  %d/%d", "%s圈  %d/%d"],
	"%s Round   Hand %d of %d": ["%s圈　 第 %d / %d 局", "%s圈　 第 %d / %d 局"],
	"Skip": ["跳过", "略過"],
	"Discard": ["出牌", "出牌"],
	"Chi": ["吃", "吃"],
	"Pong": ["碰", "碰"],
	"Kong": ["杠", "槓"],
	"Hu": ["和", "和"],
	"和  Hu": ["和牌", "和牌"],
	"碰  Pong": ["碰", "碰"],
	"槓  Kong": ["杠", "槓"],
	"槓": ["杠", "槓"],
	"Pass": ["过", "過"],
	"Skip win?": ["放弃和牌？", "放棄和牌？"],
	"Skip the win? Tap again to confirm": ["确认放弃和牌？再点一次确认", "確認放棄和牌？再點一次確認"],
	"No winner": ["流局", "流局"],
	"Discard %s and wait for": ["打出%s，听", "打出%s，聽"],
	"Discard %s. One away from ready, looking for": ["打出%s，还差一步听牌，可进", "打出%s，還差一步聽牌，可進"],
	"Suggested discard: %s": ["建议打出%s", "建議打出%s"],
	"Self-draw": ["自摸", "自摸"],
	"limit hand": ["满贯", "滿貫"],
	"hand value": ["和牌分", "和牌分"],
	"No winner this hand": ["本局流局", "本局流局"],
	"The wall ran out, so no points change hands.": ["牌墙已摸完，各家分数不变。", "牌牆已摸完，各家分數不變。"],
	"Player": ["玩家", "玩家"],
	"Change": ["本局", "本局"],
	"Total": ["总分", "總分"],
	"25 points or less: everyone pays equally.": ["和牌分不超过 25 分，三家平付。", "和牌分不超過 25 分，三家平付。"],
	"Same-turn immunity: nobody is singled out.": ["同巡免包，三家平付。", "同巡免包，三家平付。"],
	"View table": ["查看牌桌", "查看牌桌"],
	"Final standings": ["最终排名", "最終排名"],
	"Next hand": ["下一局", "下一局"],
	"Show result": ["查看结算", "查看結算"],
	"You take the table": ["你赢得了第一名", "你贏得了第一名"],
	"Second place": ["第二名", "第二名"],
	"Third place": ["第三名", "第三名"],
	"Fourth place": ["第四名", "第四名"],
	"Main menu": ["主菜单", "主選單"],
	"Play again": ["再来一场", "再來一場"],
	"Complete four sets and a pair. A set is a run of three in one suit, a triplet, or a kong of four. Seven Pairs and Thirteen Orphans also win.": ["四组面子加一对将牌即可和牌。面子可以是同花色相连的三张牌（顺子）、三张相同的牌（刻子）或四张相同的牌（杠）。七对子和十三幺也可和牌。", "四組面子加一對將牌即可和牌。面子可以是同花色相連的三張牌（順子）、三張相同的牌（刻子）或四張相同的牌（槓）。七對子和十三么也可和牌。"],
	"Claim a discard with Chi (run, only from the player on your left), Pong (triplet), Kong or Hu. Hu outranks Pong and Kong, which outrank Chi. If two players can win, the one nearest after the discarder takes it.": ["别人打出的牌可以吃、碰、杠或和。只有上家的牌可以吃。和牌优先于碰、杠，碰、杠优先于吃。多人同时和牌时，按摸牌顺序，离出牌者最近的一家和牌。", "別人打出的牌可以吃、碰、槓或和。只有上家的牌可以吃。和牌優先於碰、槓，碰、槓優先於吃。多人同時和牌時，按摸牌順序，離出牌者最近的一家和牌。"],
	"Points from different patterns add up, to a limit of 320. A single pattern worth 320 or more scores alone. Any complete hand may win: with no pattern it is worth 1.": ["各牌型分数相加，最高计 320 分。单一牌型达到或超过 320 分时，只计该牌型。没有计分牌型也可和牌，计 1 分。", "各牌型分數相加，最高計 320 分。單一牌型達到或超過 320 分時，只計該牌型。沒有計分牌型也可和牌，計 1 分。"],
	"On a self-draw everyone pays the hand’s value. On a discard, each player pays the value up to 25, and the player responsible pays the rest. A tile someone already released since the winner’s last discard is safe to follow.": ["自摸时，其余三家各付和牌分。荣和时，每家先付和牌分，最多各付 25 分，超出部分由责任家包付。和牌者上次出牌后，若有人已打出同一张牌，跟打者免包。", "自摸時，其餘三家各付和牌分。榮和時，每家先付和牌分，最多各付 25 分，超出部分由責任家包付。和牌者上次出牌後，若有人已打出同一張牌，跟打者免包。"],
}

# Pattern ID -> Simplified name and both descriptions. Traditional names
# come directly from the scoring engine.
const PATTERNS := {
	"all_sequences": ["平和", "四组顺子，没有刻子", "四組順子，沒有刻子"],
	"concealed_hand": ["门前清", "没有吃、碰或明杠", "沒有吃、碰或明槓"],
	"no_terminals": ["断幺九", "只用二至八的数牌", "只用二至八的數牌"],
	"mixed_one_suit": ["混一色", "一种花色的数牌加字牌", "一種花色的數牌加字牌"],
	"pure_one_suit": ["清一色", "只用一种花色的数牌", "只用一種花色的數牌"],
	"nine_gates": ["九莲宝灯", "门前清，同花色 1112345678999，九面听", "門前清，同花色 1112345678999，九面聽"],
	"value_honor": ["番牌", "三元牌或自风牌的刻子或杠", "三元牌或自風牌的刻子或槓"],
	"small_three_dragons": ["小三元", "三元牌中两组刻子，一对将牌", "三元牌中兩組刻子，一對將牌"],
	"big_three_dragons": ["大三元", "中、发、白各一组刻子", "中、發、白各一組刻子"],
	"small_three_winds": ["小三风", "风牌中两组刻子，一对将牌", "風牌中兩組刻子，一對將牌"],
	"big_three_winds": ["大三风", "三组风牌刻子", "三組風牌刻子"],
	"small_four_winds": ["小四喜", "风牌中三组刻子，一对将牌", "風牌中三組刻子，一對將牌"],
	"big_four_winds": ["大四喜", "东、南、西、北各一组刻子", "東、南、西、北各一組刻子"],
	"all_honors": ["字一色", "只用风牌和三元牌", "只用風牌和三元牌"],
	"all_triplets": ["对对和", "四组刻子或杠", "四組刻子或槓"],
	"two_concealed_triplets": ["二暗刻", "两组暗刻", "兩組暗刻"],
	"three_concealed_triplets": ["三暗刻", "三组暗刻", "三組暗刻"],
	"four_concealed_triplets": ["四暗刻", "四组暗刻", "四組暗刻"],
	"one_kong": ["一杠", "有一组杠", "有一組槓"],
	"two_kong": ["二杠", "有两组杠", "有兩組槓"],
	"three_kong": ["三杠", "有三组杠", "有三組槓"],
	"four_kong": ["四杠", "有四组杠", "有四組槓"],
	"two_identical": ["一般高", "同花色的两组相同顺子", "同花色的兩組相同順子"],
	"two_identical_twice": ["两般高", "两副不同的一般高", "兩副不同的一般高"],
	"three_identical": ["一色三同顺", "同花色的三组相同顺子", "同花色的三組相同順子"],
	"four_identical": ["一色四同顺", "同花色的四组相同顺子", "同花色的四組相同順子"],
	"three_similar_sequences": ["三色同顺", "万、筒、索各一组数字相同的顺子", "萬、筒、索各一組數字相同的順子"],
	"small_three_similar": ["三色小同刻", "三种花色用相同数字组成两刻一对", "三種花色用相同數字組成兩刻一對"],
	"three_similar_triplets": ["三色同刻", "万、筒、索各一组数字相同的刻子", "萬、筒、索各一組數字相同的刻子"],
	"nine_tile_straight": ["一气通贯", "同花色的 123、456、789 三组顺子", "同花色的 123、456、789 三組順子"],
	"three_consecutive": ["三连刻", "同花色且数字连续的三组刻子", "同花色且數字連續的三組刻子"],
	"four_consecutive": ["四连刻", "同花色且数字连续的四组刻子", "同花色且數字連續的四組刻子"],
	"mixed_lesser": ["混全带幺", "每组面子和将牌都含幺九牌或字牌", "每組面子和將牌都含么九牌或字牌"],
	"pure_lesser": ["纯全带幺", "每组面子和将牌都含一或九", "每組面子和將牌都含一或九"],
	"mixed_greater": ["混幺九", "只用一、九和字牌", "只用一、九和字牌"],
	"pure_greater": ["清幺九", "只用一和九", "只用一和九"],
	"final_draw": ["海底捞月", "摸到牌墙最后一张牌自摸", "摸到牌牆最後一張牌自摸"],
	"final_discard": ["河底捞鱼", "和最后一张弃牌", "和最後一張棄牌"],
	"win_on_kong": ["岭上开花", "开杠后补牌自摸", "開槓後補牌自摸"],
	"robbing_kong": ["抢杠", "和别人加杠的那张牌", "和別人加槓的那張牌"],
	"blessing_heaven": ["天和", "庄家起手即和", "莊家起手即和"],
	"blessing_earth": ["地和", "和庄家打出的第一张牌", "和莊家打出的第一張牌"],
	"thirteen_terminals": ["十三幺", "十三种幺九牌和字牌各一张，另加其中任意一张", "十三種么九牌和字牌各一張，另加其中任意一張"],
	"seven_pairs": ["七对子", "七对相同的牌", "七對相同的牌"],
	"chicken": ["鸡和", "和牌时没有其他计分牌型", "和牌時沒有其他計分牌型"],
}


static func install() -> void:
	for index in 2:
		var catalog := Translation.new()
		catalog.locale = LOCALES[index + 1]
		for source: String in TEXT:
			catalog.add_message(source, TEXT[source][index])
		for id: String in PATTERNS:
			var pattern: Array = ScoringEngine.PATTERNS[id]
			var name: String = PATTERNS[id][0] if index == 0 else pattern[2]
			catalog.add_message(pattern[1], name)
			catalog.add_message(pattern[3], PATTERNS[id][1 + index])
		for p: Array in SingaporeRules.PATTERNS.values():
			catalog.add_message(p[0], p[index + 1])
		_add_tiles(catalog, index)
		_add_results(catalog, index)
		TranslationServer.add_translation(catalog)


# Hints can stay on screen while the game is paused. Register their full
# strings so switching languages also updates a hint already in view.
static func _add_tiles(catalog: Translation, index: int) -> void:
	for tile in TileManager.TYPE_COUNT:
		var source := TileManager.name_of(tile)
		var name := TileManager.chinese_of(tile)
		if tile >= TileManager.EAST:
			name = ["东风", "南风", "西风", "北风", "红中", "发财", "白板"][tile - TileManager.EAST] if index == 0 else ["東風", "南風", "西風", "北風", "紅中", "發財", "白板"][tile - TileManager.EAST]
		elif index == 0:
			name = name.replace("萬", "万")
		catalog.add_message(source, name)
		for hint: String in ["Discard %s and wait for", "Discard %s. One away from ready, looking for", "Suggested discard: %s"]:
			catalog.add_message(hint % source, TEXT[hint][index] % name)


static func _add_results(catalog: Translation, index: int) -> void:
	for player: String in PLAYERS:
		var name: String = TEXT[player][index]
		var whose := "your" if player == "You" else player + "’s"
		var pays := "You pay" if player == "You" else player + " pays"
		catalog.add_message("You win" if player == "You" else player + " wins", name + "和牌了")
		catalog.add_message("On %s discard" % whose, name + ["放铳", "放銃"][index])
		catalog.add_message("Robbed %s kong" % whose, ["抢%s的杠", "搶%s的槓"][index] % name)
		catalog.add_message("%s released this tile first this turn and pays the balance." % player,
				["本巡由%s先打出这张牌，超出部分由其包付。", "本巡由%s先打出這張牌，超出部分由其包付。"][index] % name)
		catalog.add_message("%s the balance above the shared 25." % pays,
				["三家各付 25 分，其余由%s包付。", "三家各付 25 分，其餘由%s包付。"][index] % name)
