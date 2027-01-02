"""Draws assets/art/map_icons.png (original art): the small pictures of found places on the map and
in the journal. 11 px cells in the order of ICONS, which discoveries.gd reads from
data/map_icons.json. Each is 9 x 9 with a dark line round it.   python tools/draw_map_icons.py"""
import json
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CELL = 11
INK = "1d1626"
COLOURS = {"h": "fff2b0", "g": "ffd95c", "o": "f0ac2c", "d": "a8641c", "w": "ffffff", "s": "c4ccd8", "t": "7c869c", "T": "525a72",
           "k": "2a1c25", "b": "5ab0f0", "B": "2c6cc0", "l": "8ad45a", "L": "3c8a34", "r": "f0605a", "R": "a82c3c",
           "p": "b48af0", "P": "7446b8", "n": "a86c34", "N": "6c4026", "c": "7ce8e0", "i": "c8ecff", "y": "ecd49a", "Y": "c49c5c",
           "m": "f090b8"}
ICONS = {
    # yours
    "settlement": "g........ nrrrr.rrr nrrhrrrr. nrhhhrr.. nrhRhrRR. nRRRR.RRR n........ n........ N........",
    # what stands there: holdings.gd
    "portal": "..ttttt.. .ttgggtt. .tPPPPPt. ttPppPPtt tsPpwpPst tsPPwpPst tsPpppPst tsPPPPPst sssssssss",
    "beds": "......... n........ nww...... nwwbbbbb. nbbbbbbbn nBBBBBBBn nnnnnnnnn n.......n .........",
    "chests": "......... .nnnnnnn. nyyyyyyyn nnnnnnnnn NNNggNNNN nnnghgnnn nnnggnnnn nnnnnnnnn NNNNNNNNN".replace("NNNggNNNN", "NNNgggNNN").replace("nnnggnnnn", "nnngggnnn"),
    "workshop": "......... sssssss.. tsssssssh .tsssssTT ...sst... ...sst... ..ssstt.. .ssssttt. .TTTTTTT.",
    "fields": "g...g...g gg.ggg.gg .g.go..go .o.Yo..Yo .Y..Y...Y .l.lYl.lY nnnnnnnnn NnNnNnNnN NNNNNNNNN",
    "animals": "......... ......r.. .....www. w....wkwo ww..wwww. wwwwwwww. .wwsswww. ..wwwww.. ...o.o...",
    "defence": "ss.sss.ss sssssssss ttttttttt .sstsss.. .sskstt.. .tskttt.. .ssssss.. .sstsss.. tttttttt.",
    "trade": "....g.... .ggggggg. .g..g..g. sss.g.sss .t..g..t. ....g.... ....g.... ...ggg... ..ooooo..",
    "harbour": "nnnnnn... N...ns... N....s... N....s... N...yyy.. N...ynY.. nnnnnnnnn bNbbbNbbb BbBbBBbBb",
    "market": "rwrwrwrwr rwrwrwrwr rwrwrwrwr .w.w.w.w. .n.....n. .nlrgplrn nnnnnnnnn nNNNNNNNn nNNNNNNNn".replace(".nlrgplrn", ".nlrgpln."),
    "great hall": "g.......g .rrrrrrr. rrrrrrrrr rRRrgrRRr RRRgggRRR .yyyyyyy. .ygynygy. .yyynyyy. ttttttttt",
    # the land
    "village": "..r...... .rrr..... rrrrr.o.. .yyy.ooo. .yNyooooo .yNy.yyy. .....yNy. .gg..yNy. ggggggggg",
    "ruin": "ssss.ssss swts.swts .st...st. .st...st. .st...... .st...st. .st.t.st. ssss.ssss tttttttt.",
    "wreck": "....N.... .ww.N.... .wwwNw... .wwwNww.. ..w.N.... N...N...N nnnnnkknn .NnnnknN. bbBbbbBbb",
    "waterfall": "tttttttTT tibwibwtT tbwbbibtT .bibwbb.. .wbbibw.. .bibbwb.. wbwbbiwbw bwwbwwbww .bBbbBbb.",
    "windmill": "w.....w.. .w...w... ..w.w.... ...N..... ..w.w.... .wyyyw... wyyyyyw.. .yyNyy... .yyNyyY..",
    "abandoned farm": "......... ...n..... ..nnn.... .nnnnn... .yyyyy.n. .yNNyynn. .yNNyynNn g.g.gnnnn ogogonnnn",
    "shrine": "...rrr... .rrrrrrr. rrRRRRRrr ..n...n.. ..n.g.n.. ..nghgn.. ..n.w.n.. .ttttttt. ttttttttt",
    "travelling merchant": ".wwwwww.. wwrwwrww. wwrwwrww. wwrwwrww. nnnnnnnn. nnnnnnnnN .NN..NN.. NssNNssN. .NN..NN..",
    "old king": "...g.g.g. ...ggggg. ....sss.. ....sst.. ...sssst. ...sssst. ....sst.. ...tttttT ...TTTTTT",
    "standing stones": "......... ...ss.... .s.st..s. ss.st.ss. st.tt.st. st....st. tt.ss.tt. ...st.... ...tt....",
    "watchtower": ".rrrrrrr. RRRRRRRRR .nyyyyyn. .nykykyn. nnnnnnnnn ..n.N.n.. ..nN.Nn.. ..n.N.n.. ..nN.Nn..",
    "old workshop": ".......t. .......t. ..o....t. .ogo.kkkk .oho.kook ooooooook .TTTTTTTk ...TTT... ..TTTTT..",
    "mushroom ring": "......... ...rrr... ..rwrwr.. ...rrr... rrr.y.rrr rwr.y.rwr .y.....y. .y.rrr.y. ...rwr...",
    "great oak": "..lll.... .lllllll. llLlllLll lllllllll lLlllllLL .LLlnlLL. ....n.... ...nnN... ..nnNNn..",
    "fishing dock": "......... ..n...n.. ..n...n.. nnnnnnnnn NNNNNNNNN ..n...n.. bbnbbbnbb bBnbBbnBb bbbbbbbbb",
    "logging camp": "......... ......ss. .....ssst ...nnsss. ...n..s.. ..yn...... .yyyNNNNN yYYyNnNnN .yyyNNNNN".replace("..yn......", "..yn....."),
    "witch's hut": "....P.... ...PPP... ..PPPPp.. .PPPPPPp. PPPPPPPPp .NnnnnN.. .NnggnN.. .NnggnN.l .NnnnnNll",
    "bandit camp": "....R.... ....RR... ...rrr... ..rrkrr.. .rrkkkrr. rrkkkkkrr ......... n.s...s.n .nsssssn.",
    "graveyard": "...sss... ..sssst.. ..stttt.. ..sssst.. ..sttst.. ..sssst.. ..sssst.. .lsssstl. LlLlLlLlL",
    "totem poles": "..rrr.... b.rwr.b.. bbrrrbb.. ..ggg.... ..gkg.... ..ggg.... ..bbb.... ..bwb.... ..bbb....",
    "obelisk": "....y.... ...yyY... ...yyY... ...ykY... ...yyY... ...ykY... ...yyY... ..yyyYY.. .yyyyyYY.",
    "giant skeleton": ".wwwww... wwwwwww.. wkkwkkw.. wkkwkkw.. wwwwwww.. .wsksw... .wwwww.ww .w.w.w.ww ........ww".replace("........ww", ".......ww"),
    "lost caravan": "......... ..w.w.w.. .w.w.w.w. .w.....w. nnnnnnnn. .NNNNNNNn .N....N.. N.N..N.N. yNyyyyNyy",
    "fallen star": "g......... .g..o.... ..go..... ..ohg.... ...hhp... ..ppwpp.. .TppppPT. TTTPPPTTT .TTTTTTT.".replace("g.........", "g........"),
    "igloo": "......... ...www... .wwiwww.. .wiwwiww. wwwwwwwii wiwkkkwwi wwwkkkwiw wiwkkkwww .........",
    "hot spring": "..w...w.. .w...w... ..w...w.. ......... ..ttttt.. .tcccccT. tccwcccbT .tcbbbbT. ..TTTTT..",
    "old quarry": "nnnnnn... n....N... n....s... nn..sss.. nN..sst.. n....t... ssst..... ssttsst.. ssttsstt.",
    "white lighthouse": "...RRR... hh.ggg.hh hhhgwghhh ...RRR... ...www... ...rrr... ...www... ..rrrrr.. .ttttttt.",
    "slime court": "g...g...g gg.ggg.gg ggggggggg grgbgbgrg ..PPPPP.. ..PpppP.. ..PpppP.. .PPPPPPP. ppppppppp",
    "boar den": "...lll... ..lllll.. nnnnnnnnn NNNNNNNNN .nnkkknn. wnkkkkknw wnkkkkknw wwkkkkkww .wkkkkkw.",
    "crab altar": "..p.p.p.. ..ppppp.. ...pwp... r..www..r sssssssss ttttttttt .L.LLL.L. .ppp.ppp. .ppp.ppp.",
    "toad pond": ".cc...cc. lckl.lkcl lllllllll LkkkkkkkL LLLLLLLLL .LLsssLL. lLLsssLLl lL.bbb.Ll tttbbbttt",
    "yeti den": "...www... ..wwwww.. .wwiiiww. wwiiiiiww iiwkwkwii iikkkkkii ibkkkkkbi ibkkkkkbi iikkkkkii",
    "worm pit": "......... ..w.w.w.. .ww.w.ww. .wwNkNww. yywkkkwyy ywNkkkNwy yywwkwwyy .yyyyyyy. ..YYYYY..",
    "giant seat": ".tt.t.tt. .ttttttt. .ttogott. .togogot. .ttogott. ttttottttt tssssssst tsssssssT TTTTTTTTT".replace("ttttottttt", "ttttotttt"),
    "sea lighthouse": "...RRR... hh.ggg.hh hhhgwghhh ...RRR... ...www... ...rrr... ..wwwww.. .ttttttt. bBwbBbwBb",
    "frost isles": "....w.... ...www... ..wwwww.. .wwwwwww. wwwwwwwww .ttttttt. bBwbBbwBb BbwBwBwbB .........",
    "palm isles": "..ll.LL.. .lllLLLL. ll.nn.LL. l..nn..L. ...nn.... ..yyyyy.. .yyyyyyy. bBwbBbwBb BbwBwBwbB",
    "fire isles": "....R.... ...RoR... ...nRn... ..nnonn.. ..nNRnn.. .nnnRnnn. nnNnonnNn bBwbBbwBb BbwBwBwbB",
    # people
    "home": "....r.... ...rrr..n ..rrrrr.n .rrrrrrrn rrrrrrrrr .yyyyyyy. .yNNybby. .yNNybby. .yNNyyyy.",
    "raiders": "s.......s ss.....ss .ss...ss. ..ss.ss.. ...srs... ..rr.rr.. nrr...rrn .nn...nn. n.n...n.n",
    "carrier": "......... .wwwwww.. wwrwwrww. wwrwwrww. nnnnnnnnn NnNnNnNnN .NN...NN. NsNN.NsNN .NN...NN.",
    "cargo boat": "....n.... .wwwnw... .wbwnwb.. .wbwnwb.. .wbwnwb.. ....n.... nnnnnnnnn NnnnnnnnN .bNNNNNb.",
    "sailing boat": "....n.... ...wnw... ..wwnww.. ..wwnww.. .wwwnwww. wwwwnwwww ....n.... rnnnnnnnr .rrrrrrr.",
    # ways down
    "cave": ".nnnnnnn. nNNNNNNNn nkkkkkkkn nkknnnkkn nkk.n.kkn nkkkkkkkn nkkgkgkkn nkgkkkgkn nkkkkkkkn",
    "sinkhole": ".llllllll llttttlll lttTTTtLl ltkkkkTtL ltkkkkktL lttkkkTtL llttttttL .LlllllL. .........",
    "hollow_tree": "..lllll.. .lllLlll. llLlllLll .LlnnnlL. ..nnnnN.. ..nkkkN.. .nnkkkNN. .nkkkkkN. nnkkkkkNN",
    "crevasse": "iiiiiiiii iiwiibBii iwiibBBii iiibBkBii iiBkkBiii iBkkBiiwi iBkBiiiii iiBiiwiii iiiiiiiii",
    "well": ".nnnnnnn. nnnnnnnnn ..N.t.N.. ..N.t.N.. ..NnnnN.. .sssssss. stkkkkkts sttttttts .sssssss.",
    "hillside": "..lllll.. .lllllll. llYYYYYll lYYYYYYYL YYYkkkYYY YYkkkkkYY YYkkkkkYY YYkkkkkYY YYkkkkkYY",
    "river cave": "..lllll.. .lllllll. lYYYYYYYL YYYkkkYYY YYkkkkkYY YYkbbbkYY YYbbwbbYY bbwbbbwbb bbbwbbbbB",
    "deep shaft": ".TTTTTTT. TtttttttT TtPPPPPtT TtPkkkPtT TtPkkkPtT TtPkkkPtT TtPPPPPtT TtttttttT .TTTTTTT.",
    # below
    "mine": "...sss... .ss.n.ss. s...n...s ....n.... ....n.... .kkkkkkk. .oTgTToT. .kTTTTTk. ..s...s..",
    "grotto": "....c.... ...cic... .c.cic.b. .cicib.bb .cicibpb. cciccbppb ccicbbppb .TTTTTTT. TTTTTTTTT",
    "cave place": "....t.... ...ttt... ...khk... ..khghk.. ..kgogk.. ..khghk.. ...khk... ...ttt... ..ttttt..",
    "core shaft": ".TTTTTTT. TtttttttT TtrrrrrtT TtrooortT TtroyortT TtrooortT TtrrrrrtT TtttttttT .TTTTTTT.",
    "old crypt": "....T.... ..ttttt.. .ttwwwtt. ttwkwkwtt twwwwwwwt .tkkkkkt. .tkkkkkt. .tkkkkkt. tttkkkttt",
    "drowned temple": "..ttttt.. .ttttttt. ttttttttt .tbbbbbt. .tbbbbbt. .tbbwbbt. .tbbbbbt. .tbbbbbt. ttbbbbbtt",
    "clockwork vault": ".yyyyyyy. yoooooooy yotytytoy yooytyooy yoytttyoy yooytyooy yotytytoy yoooooooy yyyyyyyyy",
    "cave house": "......... .TTTTTTT. TTtttttTT TtttttttT TtgtkktgT TttkkkktT TttkkkktT TttkkkktT .........",
}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


if __name__ == "__main__":
    sheet = Image.new("RGBA", (CELL * len(ICONS), CELL))
    for n, (name, text) in enumerate(ICONS.items()):
        rows = text.split()
        assert len(rows) == 9 and all(len(row) == 9 for row in rows), (name, [len(row) for row in rows])
        solid = {(x + 1, y + 1): key for y, row in enumerate(rows) for x, key in enumerate(row) if key != "."}
        for x in range(CELL):
            for y in range(CELL):
                if (x, y) in solid:
                    sheet.putpixel((n * CELL + x, y), rgb(COLOURS[solid[x, y]]))
                elif any((x + a, y + b) in solid for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    sheet.putpixel((n * CELL + x, y), rgb(INK))
    sheet.save(os.path.join(ROOT, "assets", "art", "map_icons.png"))
    with open(os.path.join(ROOT, "data", "map_icons.json"), "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(list(ICONS)) + "\n")
    print(len(ICONS), "icons")
