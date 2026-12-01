extends RefCounted
var failures:Array=[]
var results:Dictionary={}
func check(ok:bool,name:String) -> void:
 results[name]=ok
 if not ok:failures.append(name)
 print("ACCEPT_V3 ",name,"=",ok)
func frames(app,count:int=6) -> void:
 for i in range(count):await app.get_tree().process_frame
 if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(app,label:String) -> void:
 if DisplayServer.get_name()=="headless":return
 print("PNG_BEGIN "+label)
 print(Marshalls.raw_to_base64(app.get_viewport().get_texture().get_image().save_png_to_buffer()))
 print("PNG_END "+label)
func widgets(node:Node,type_name:String) -> Array:
 var out=[]
 if node.is_class(type_name):out.append(node)
 for c in node.get_children():out.append_array(widgets(c,type_name))
 return out
func press(node:Node,prefix:String) -> bool:
 for b in widgets(node,"Button"):
  if b.text.begins_with(prefix):
   b.pressed.emit()
   return true
 return false
func advance_to(app,time:float) -> void:
 for i in range(2000):
  if not app.ecology.running or app.ecology.elapsed>=time:break
  app.ecology.advance(.05)
  app.world.sync_actors(.05)
  if i%4==0:await app.get_tree().process_frame
func run(app) -> void:
 app._close_modal()
 app.guide.restart()
 await frames(app)
 capture(app,"v3_overview")
 # 婵犵數濮烽弫鍛婃叏閻戣棄鏋侀柟闂寸绾剧粯绻涢幋娆忕仾闁稿鍊濋弻鏇熺箾瑜嶉崯顐︽倶婵犲洦鐓欓柛蹇氬亹閺嗘﹢鏌涢弬璺ㄧ伇濠㈣娲熷畷绋课旀担鍝勫妇闂備礁澹婇崑鍛崲瀹ュ憘锝夊川婵犲啫寮块柣鐔哥懃鐎氼噣宕ｉ埀顒勬⒑閸濆嫮鐒跨紓宥勭椤曪綁顢楅崟顐㈢€銈嗘濡嫰鍩€椤掑鐏︽慨濠呮缁瑥鈻庨幆褍澹勯梻浣告啞濮婂綊宕归崹顕呭殨閻犲洦绁村Σ鍫熶繆椤栨稓鐭嬫俊顐㈠暙閻ｅ嘲顫滈埀顒佷繆閹间礁围闁搞儯鍔岀粈瀣⒒閸屾艾鈧兘鎮為敂鐣岀濠电姴娲ょ紒鈺呮煕濡ゅ啫鈧絽鈽夐姀鐘殿槰濡炪倖妫佹竟鍫ュ箺?闂傚倸鍊搁崐宄懊归崶顒夋晪鐟滃秹锝炲┑瀣櫇闁稿矉濡囩粙蹇旂節閵忥絽鐓愰柛鏃€娲滅划濠氬冀椤撶喓鍘卞銈嗗姧缁插墽绮堥埀顒傜磼閻愵剙鍔ゆ繛纭风節瀵鈽夊Ο婊勬瀹曟﹢濡搁妷銉闂傚倷绀侀幗婊堝窗鎼淬劌绠犳慨妞诲亾鐎殿喛顕ч埥澶愬閳哄倹娅囬梻浣瑰缁诲倸螞濞戔懞鍥Ψ瑜忕壕钘壝归敐鍡楃祷濞存粓绠栧娲川婵犲倸袝闂佸摜濮甸〃濠囧箖閿熺姴鍗抽柕蹇ョ磿閸樼敻姊绘笟鍥у伎缂佺姵鍨块幃姗€鎮╃紒妯煎幗闂侀潧顭梽鍕Φ濠靛鐓涚€光偓鐎ｎ剛鐦堥悗瑙勬礋娴滆泛顕ｉ幘顔藉€烽柤纰卞厵閸嬫牠姊婚崒娆戭槮闁圭⒈鍋嗛幃顕€顢曢敃鈧粈澶屸偓鍏夊亾闁告洦鍋嗛崣鈧┑鐘灱濞夋稖鐧岄梺缁樻煥閹芥粓鎮风憴鍕╀簻闁哄秲鍔嬬欢閬嶆煕閻愯泛鐨虹紒杈ㄦ崌瀹曟帒顫濋钘変壕闁绘垼濮ら崐鍧楁煥閺囩偛鈧爼鍩€椤掆偓閸熸潙鐣烽妸銉桨闁靛牆鎳忛崰妯讳繆椤愩垹鏆欓柍钘夘槸椤繈顢橀悤浣告櫗婵犵數濮烽。钘壩ｉ崨鏉戝瀭妞ゆ牗绮嶆刊浼存煥閺囩偛鈧摜鎲撮敃鍌涘€甸柨婵嗛閺嬬喖鏌ｉ幘瀛樼缂佺粯鐩獮瀣攽閸℃艾鐓樺┑鐘媰鐏炵晫浠搁梺鍝勭灱閸犳牠骞嗛崒鐐蹭紶闁靛鐏濆鍫熲拺闁告繂瀚悞璺ㄧ磽瀹ュ嫮绐旀鐐插暣閸╋繝宕掑☉姘毙ゆ俊鐐€栭崝鎴﹀垂閸︻厽鏆滄い鏍仦閳锋帒霉閿濆嫯顒熼柣鎺斿亾閵囧嫰骞嬪┑鍥舵＆濡ょ姷鍋為崝娆撳箠閿熺姴围闁稿本鐭竟鏇㈡⒒閸屾氨澧涚紒瀣箻瀹曟垿濮€閳垛晛浜鹃悷娆忓缁€鈧悗瑙勬处閸撴繈鎮橀幒鎾剁瘈闂傚牊绋戦埀顒佹倐楠炲鏁撻悪鈧弫?6 婵犵數濮烽弫鍛婃叏閻戣棄鏋侀柟闂寸绾剧粯绻涢幋娆忕仾闁稿鍊濋弻鏇熺箾瑜嶉崯顐︽倶婵犲洦鍊垫鐐茬仢閸旀碍淇婇锝囨创闁靛棗鎳橀獮鎾诲箲濡も偓缂嶅﹪骞冮埡渚囧晠妞ゆ梻鍘ф竟鍫ユ⒒娴ｈ櫣甯涢悽顖涘浮閹ê顫濈捄浣曪箓鏌涢弴銊ョ仩缂佺姵濞婇弻娑㈠焺閸愶缚娌繝銏ｎ潐濞茬喎顫忕紒妯诲濞撴凹鍨抽崝鎼佹⒑閹稿孩纾搁柛濠冾殘濡叉劙鎮欑€靛摜鐦堥梺绋胯閸婃洖鈻撻妸锔剧瘈闁汇垽娼ф牎闂佺厧缍婄粻鏍箖濞嗘劗绡€闁搞儯鍔庨崢鎾绘⒑閸涘﹦绠撻悗姘煎墴閸┾偓妞ゆ帒鍋嗛悞楣冩煃缂佹ɑ灏い顓滃姂瀹曞ジ鎮㈤崣澶婎伖闂傚倸鍊风欢锟犲磻閸℃稑纾绘繛鎴欏灪閸ゆ劖銇勯弽銊р姇婵炲懐濞€閺岀喓绱掗姀鐘崇亶闂佺粯鎸荤粙鎴︽箒闂佹寧绻傞幊蹇涘箟閸濄儮鍋撳☉娆戠畵妞ゎ亜鍟存俊鑸垫償閳ヨ尙鍑圭紓鍌欐祰椤曆囨偋閹捐违濞达綀鍊介弮鈧幏鍛存偡闁腹鍋撻幘缁樷拺闁诡垎鍛啈濡炪値鍋勯ˇ鐢搞€佸顑╃喖鎳￠妶鍥╂闂備焦鐪归崹钘夘焽瑜庣粋鎺楁晝閸屾稓鍘遍梺闈涱焾閸庢娊宕洪敐鍡╂闁绘劖娼欐慨宥嗩殽閻愬澧柟宄版噽閹叉挳宕熼鍌氱悼闂傚倸鍊烽悞锔锯偓绗涘懏宕查柛宀€鍋涚粻鐔哥箾閹寸偟鐭ゆ俊鎻掋偢閹宕归锝囧嚒闁诲孩鐭崡鎶芥偘椤曗偓瀹曞爼顢楁径瀣珜濠电偠鎻紞鈧柕鍡忓亾闂?== 闂傚倸鍊搁崐鎼佸磹閹间礁纾瑰瀣捣閻棗銆掑锝呬壕濡ょ姷鍋涢ˇ鐢稿极閹剧粯鍋愰柛鎰级閻ゅ嫰姊绘担鍛婂暈闁圭妫濆畷銊╊敍濠婂啫鑴梻鍌氬€风粈渚€骞栭位鍥ㄥ閺夋垵鐎悷婊呭鐢帒效閺屻儲鐓ラ柡鍥╁仜閳ь剙缍婇幃锟犳偄閸忚偐鍘搁梺绋挎湰缁嬫垿顢氬鍫熺厵闁圭粯甯楅崯鐐烘煏閸パ冾伃闁糕晪绻濆畷鎺戭煥閸愩劎鍝楅梻鍌欑閹碱偊鎯屾径宀€绀婂〒姘ｅ亾闁绘侗鍠氶埀顒婄秵閸犳宕愰悜鑺ョ厱闁斥晛鍘鹃鍫熷€堕柕澶嗘櫆閻撳啰绱撴担鑲℃垵鐣峰畝鈧埀顒冾潐濞叉牠濡剁粙娆惧殨闁圭虎鍠楅崑鍕煕濠靛棗顏╂慨瑙勫絻閳规垿鎮╅崹顐ｆ瘎闂佺顑囬崑銈呯暦瑜版帒閱囬柡鍥╁枑濞呮柨鈹戦敍鍕杭闁稿﹥鍨垮畷婵嗩吋婢跺浠悷婊冪箰鍗?>= 5闂?
 var roster_n:int=app.sim.state.residents.size()
 check(app.world.runtime==app.ecology and app.world.people.size()==roster_n and roster_n>=5,
  "live_selectable_actors:%d" % roster_n)
 # 闂傚倸鍊搁崐宄懊归崶顒夋晪鐟滃酣銆冮妷鈺佷紶闁靛／鍜佹Ц濠电姷鏁告慨鎾磻閸℃稒鍊垮ù鐘差儐閻撶姴鈹戦钘夊闁逞屽墯椤ㄥ棛绮欐径濠庡悑濠㈣泛顑囬崢鐢告煛婢跺﹦澧曞褌绮欓幃楣冩焼瀹ュ棛鍘遍梺闈涱焾閸庨亶鍩€椤掆偓缂嶅﹥淇婇悽绋跨妞ゆ柨澧介弶鎼佹⒑鐟欏嫬绀冩繛澶嬬洴璺柍褜鍓熷?52px闂傚倸鍊搁崐鎼佸磹閹间礁纾归柣鎴ｅГ閸婂潡鏌ㄩ弮鍫熸殰闁稿鎸剧划顓炩槈濡娅ч梺娲诲幗閻熲晠寮婚悢灏佹瀻闂勫洭顢氳鐓ゆい鎿冩娇閳ь兛绀侀埢搴ㄥ箻瀹曞浂妲堕柣鐔哥矊閻偐鍒掗鐔风窞闁归偊鍘搁幏娲⒑閸︻収鐒炬繛鎾棑缁骞樺ǎ顑跨盎闂佹寧妫侀褔鎮橀敐澶嬬厵闁告瑥顦扮亸锕傛煛娴ｇ鏆ｇ€规洘甯掗～婵囶潙閺嵮勬珝缂傚倸鍊搁崐椋庢閿熺姴绐楁慨妯挎硾缁犵娀鏌熼幆褏鎽犳繛鍛█閺屻倗鍠婇崡鐐差潾缂佺偓鍎抽妶鎼佸蓟閺囩喓绡€闊洦娲滈弳鐘绘⒑閸涘﹦绠栨俊鐐扮矙瀵鍨惧畷鍥ㄦ畷闁诲函缍嗛崜娑㈡儊閸儲鍊甸悷娆忓婢跺嫬霉濠婂嫮绠炴鐐茬箻瀹曘劑寮堕幋婊呯倞闂備線娼чˇ顓㈠磹閺囥垹绠洪悗锝庡枟閳锋垿鎮归崶褍绾ч柛鐐差槹閵囧嫰顢曢姀鈺傂﹂柣鎾卞€栨穱濠囶敍濞嗘帩鍔呴梺缁樻煥濡瑦绌辨繝鍥舵晬婵炴垵宕崝宀勬⒑閸濆嫭顥欓柛妤€鍟块～蹇曠磼濡顎撻梺鍛婄☉閿曘儵宕曢幘缁樷拺缂佸灏呭銉╂煙鐠囇呯瘈鐎殿喗鐓￠幊婊堟偨濞堟寧绁梺璇插嚱缂嶅棝宕戦崟顒傤浄妞ゆ挶鍨洪埛鎴︽煟閻斿憡绶查柍閿嬫⒒缁辨帡顢氶崨顓犱桓闂佺硶鏅滈惄顖炵嵁閹烘嚦鏃€鎷呴崫鍕疄闂傚倷绀侀幖顐⒚洪姀銈呯閻忕偛澧介々鏌ユ煟閹邦剚鎯堥柛鎰ㄥ亾闂備胶鍋ㄩ崕鏌ュ几婵傜缁╁ù鐘差儐閻撳啴鏌嶆潪鎵槮闁哄棙鐟х槐鎺楀箵閹烘繄鍚嬮梺鍝勭灱閸犳牠骞婇悙鍝勎ㄧ憸蹇涙偂婢跺á鏃堟偐闂堟稐绮剁紓浣虹帛鐢繝宕洪埀顒併亜閹烘埊鍔熺紒澶屾暬閺屾盯鎮╁畷鍥р拡缂備緡鍠栭…宄邦嚕婵犳艾唯闁挎梹鍎抽獮宥呪攽閻愬樊鍤熼柛妯犲洦鍋ら柕濞垮劗濡插牏鎲搁弮鍫濊摕闁绘梻鈷堥弫濠囨煠婵劕鈧鎮伴姀鐘斀妞ゆ梻銆嬮弨缁樹繆閻愯埖顥夐柣锝囧厴婵℃悂鏁傞崜褏妲囬梻浣侯焾閺堫剟宕欓悷閭︾劷闁瑰墽绮埛鎺懨归敐鍛喐缂佸妞介弻锟犲焵椤掑嫭鐒肩€广儱鎳庨悗顓㈡⒑閼姐倕鏋戦悗姘墦閺佹劖寰勬繝鍕澑婵＄偑鍊栭幐楣冨窗閹惧墎鐭撻柛顐ｆ礃閳锋垿姊婚崼鐔惰吂婵炴垶鐭▽顏堟煕閹炬ぞ绀佹禍浠嬫⒒閸屾瑦绁版い鏇嗗嫷娈介柛婵勫劤娑撳秶鈧箍鍎遍ˇ顖滃閸ф鈷戞い鎺嗗亾缂佸鏁诲畷鎴犫偓锝庡亞缁♀偓婵犵數濮撮崐鎼佺嵁濡崵绠剧€瑰壊鍠曠花濂告煛閸涱喚鍙€闁哄本鐩崺鍕礂閻欌偓娴滄粓顢氶敐澶婇敜婵°倓璁查幏娲⒑閻撳寒娼熼柛濠冩礋瀵悂骞嬮悙鐢电槇闂侀潧绻嗗Σ鍕嚀閸ф鐓曢柍瑙勫劤娴滅偓淇婇悙顏勨偓鏍暜婵犲洦鍊块柨鏇炲€哥壕褰掓煙閹殿喖顣奸柣鎾寸懄閵囧嫰寮村Δ鈧禍鍓х磽娴ｅ搫校闁绘濞€閻涱噣宕橀鑲╁幐闂佸憡鍔忛弲娑㈡偟娴煎瓨鈷戦柛锔诲幘鐢盯鎮介娑樻诞妤犵偞鍔欐俊鍫曞幢閺囩姷鐣鹃梻浣虹帛閸旓附绂嶅鍫濈劦妞ゆ帊鑳舵晶鐢告煙椤斻劌鍚橀弮鍫濈妞ゅ繐妫涢崢顖炴⒒娴ｅ憡璐￠柛搴涘€濋獮鎰偅閸愶腹鍋撻崨瀛樼叆閻庯絺鏅濈粻姘渻閵堝棛澧柣鐔村姂椤㈡鎮㈤崗鑲╁幗闂佸搫鍊圭€笛囁夐姀銈嗙厸閻忕偛澧藉ú瀛樸亜閵忊剝绀嬪┑顔瑰亾闂佸疇妫勫Λ娆撍夐敐澶嬧拻濞达絼璀﹂悞楣冩煥閺囨ê鈧繈鍨鹃敃鍌涘€诲┑顔藉姀閸嬫挻绗熼埀顒€顕ｉ鈧畷濂告偄閸濆嫬笑闂佽楠哥粻宥夊磿閸楃倣娑樷槈閵忕姴鍋嶉梻渚囧墮缁夌敻宕戦埄鍐瘈濠电姴鍊搁弳锝夋煕濞嗗繐顏╅柍瑙勫灴閺佸秹宕熼浣圭槗闂備浇顕栭崰妤呮偡閳哄懎绠栧ù鐘差儐閸嬨劑鏌ｉ姀鐘典粵婵炲牅绮欏濠氬磼濞嗘埈妲梺鍦拡閸嬪棛鍒掗弮鍫濊摕闁靛鍎抽ˇ顕€鏌熼崗鑲╂殬闁告柨鐭傞幃鈥斥攽鐎ｎ偆鍘搁梺鍛婂姂閸斿矂鍩€椤掑倹鏆€规洘鍨块獮姗€鎳￠妶鍛偊闂備礁澹婇悡鍫ュ窗閺嶃劍鍙忛幖娣妽閻撶喖骞栧ǎ顒€鐏╅柛銈庡墴閺屾盯鎮╅搹顐ゆ闂佸憡甯楃敮鈥愁嚕椤曗偓瀹曞ジ鎮ゆ担璇℃濠电姷鏁搁崑鐐烘偩椤忓牆鍨傚┑鐘宠壘缁犵娀鏌熼崜褍鍔﹂柍褜鍓ㄧ粻鎾翠繆閹间礁鐓涘ù锝勮濡茬増淇婇悙顏勨偓鏍洪弽顓炵疇濠㈣埖鍔曠壕濠氭煙閻愵剛绐為柡鍐ㄧ墕缁€鍐煥濠靛棙鍣稿瑙勬礋閺岋綁鎮㈤崫銉﹀櫑闁诲孩鍑归崢鍓у垝閸儱绀冩い鏃傛櫕閸橀亶姊洪崫鍕殜闁稿鎸婚妵鍕Ω閵夘垵鍚悗瑙勬礃濡炰粙宕洪埀顒併亜閹哄秹妾峰ù婊勭矒閺岀喖鎮滃Ο铏逛淮闂侀€炲苯澧紓宥咃工閻ｇ兘鎮界粙璺ㄥ姦濡炪倖宸婚崑鎾淬亜椤忓嫬鏆ｅ┑陇鍩栭幆鏃堝灳閼碱剙鍤┑鐘垫暩閸嬬姷浜稿▎鎾崇獥闁哄诞鍛濠电偛妯婃禍婊堟倿?
 var ui_col=app.find_child("UIColumn",true,false)
 var col_w:float=(ui_col as Control).size.x if ui_col!=null else 0.0
 check(app.world.size.x>app.size.x*.50-col_w*0.15 and app.world.size.y>app.size.y*.4 and app.world.size.x>col_w*1.5, "scene_is_primary_play_area:%.0f%%" % (app.world.size.x/app.size.x*100.0))
 check(app.guide.step==0,"tutorial_does_not_advance_itself")
 # 闂傚倸鍊搁崐鎼佸磹瀹勬噴褰掑炊椤掑鏅悷婊冪箻楠炴垿濮€閵堝懐顔婂┑掳鍊愰崑鎾剁棯閸撗呭笡缂佺粯鐩獮瀣枎韫囨洑鎮ｇ紓鍌欒兌婵攱绻涢埀顒勬煟閹垮啫浜扮€规洖鐖兼俊姝岊槷濠殿喖娲?id 闂傚倸鍊搁崐鎼佸磹閹间礁纾归柣鎴ｅГ閸婂潡鏌ㄩ弴鐐测偓褰掑磿閹寸姵鍠愰柣妤€鐗嗙粭鎺楁煕閵娿儱鈧潡寮婚敐澶嬪亜缂佸顑欏Λ鍡涙⒑閸濆嫭锛旈梻鍕婵＄敻宕熼姘鳖唺閻庡箍鍎卞ù鍌毼ｉ纰辨富闁靛牆妫欑粈瀣瑰鍐煟鐎殿喖顭烽幃銏ゅ礂閻撳簼缃曢梻浣稿閸嬪棝宕伴幘璇茬闁跨喓濮甸埛鎴犵磼鐎ｎ厼鍔垫い顐畵閺屾盯寮埀顒勫垂閸噮鍤曢悹鍥ㄧゴ濡插牊鎱ㄥ鍡椾簼闁告洖鍟村娲川婵犲啫鐦烽梺鍛婁緱閸ㄦ壆鏁幒妤佲拻闁稿本鐟чˇ锕傛煙绾板崬浜版鐐诧龚缁犳稑鈽夊Ο鑲╂毇闂備胶顭堥惉濂稿磻濞戙垺瀚呴柣鏂垮悑閻撶喖鏌￠崘銊﹀偍闁逞屽厴閸嬫捇姊虹粙娆惧剱闁瑰憡鎮傞崺銉﹀緞婵炵偓鐎哄銈嗘寙閸屾粌鍤梻渚€鈧稓鈹掗柛鏂跨箻钘濋悗闈涙憸绾惧ジ寮堕崼娑樺缂佹纰嶇换娑㈡偂鎼达絿顔掓繝纰樺墲閻℃洟藝閺屻儲鈷戞繛鍡欏亾椤仩ident_01闂傚倸鍊搁崐鎼佸磹閹间礁纾归柣鎴ｅГ閸ゅ嫰鏌涢锝嗙缁炬儳顭烽弻鏇熺箾閻愵剚鐝旂紒鐐劤濞硷繝寮婚妶鍡樺弿闁归偊鍏橀崑鎾诲冀閵娿儱鐏佹繝闈涘€搁幉锟犳偂閵夛妇绡€闂傚牊绋掗ˉ鐐差熆鐠哄搫顏柕鍥у椤㈡洟鏁愰崱娆樻О闂備線鈧稓鈹掗柛鏂跨焷閻忔帡姊洪崜鑼帥闁哥姵宀稿畷銏ゎ敃閿旇В鎷洪梺鍛婄箓鐎氼厽鍒婃總鍛婄厱闁规儳顕ú鎾煕閳规儳浜炬俊鐐€栧濠氬磻閹剧粯鐓曟俊顖濆吹閻帞鈧娲橀崹鍧楃嵁濡偐纾兼俊顖滃帶楠炲牓姊绘担绛嬫綈濠㈢懓顑夊鎻掆槈濞嗗海绠氶梺绋跨箳椤戞洘绂嶅鍫熺厪濠㈣埖绋戦々顒佺箾閹绘帞鎽犻柟渚垮妽缁绘繈宕橀埞澶歌檸闁诲氦顫夊ú锕傚磻婵犲倻鏆﹂柣鏃傗拡閺佸洭鏌ｉ幇銊︽珕閻庢碍鐩濠氬磼濞嗘帒鍘″銈庡幖閻楀繘骞戦姀銈呯闁绘鏁搁悡鎾绘⒑鐟欏嫬绀冩繛澶嬬洴瀹曠懓鈹戦崶銉ょ盎闂佽宕樺▔娑㈠几鎼达絿纾奸柛鎾茬娴犻亶鏌″畝鈧崰鏍蓟閸ヮ剚鏅濋柍褜鍓熼悰顕€寮介妸褏顔曢梺鍓插亞閸犲酣鎮樼€涙ɑ鍙忓┑鐘插暞閵囨繈鏌熷畷鍥т槐濠碉紕鍏樺畷姗€宕ｉ妷鈺佷粣闂佽姤蓱缁诲啴濡甸崟顖氬唨妞ゆ劦婢€缁爼姊哄Ч鍥р偓婵堢不閺嶎厼钃熸繛鎴炃氬Σ鍫熸叏濡も偓閻楀﹪寮ィ鍐┾拺闁告稑锕﹂幊鍐磼缂佹ê鐏╅柟骞垮灩閳规垹鈧綆鍋掑Λ鍐ㄢ攽閻愭潙鐏卞ù婊庡墴瀹曪綁寮撮姀鈾€鎷洪梺鍛婄缚閸庤鲸绂掕閺屾稒鎯斿☉妯峰亾濠靛宓侀柛顐犲劚鎯熼梺鍐叉惈閸婂憡绂掗銏♀拻濞撴艾娲ゅ鍧楁⒒閸曨偄顏柛鈹垮灲瀹曞ジ濡烽敃鈧埀顒傛暬閹嘲鈻庤箛鎿冧痪缂佸墽鍋撻幃鍌炲蓟濞戞瑦鍎熼柕濞垮€栭崰姘渻閵堝啫鐏拑杈╃磼閾忚娅曠紒顔界懅閹瑰嫰鈥﹂幋鐐愮偤姊婚崒娆戝妽閻庣瑳鍛床闁稿瞼鍋涚粻鐘碘偓骞垮劚濡盯鎮?
 var first_id:String=str(app.roster.keys()[0])
 app.roster[first_id].pressed.emit()
 check(app.guide.step==1,"tutorial_select_person_widget")
 app.task_select.select(0)
 app.task_select.item_selected.emit(0)
 check(app.guide.step==2 and app.board.assignments[first_id].task=="rest","tutorial_change_task_widget")
 app._show_dispatch()
 var route=app.modal.find_child("Policy_route",true,false)
 check(route!=null,"dispatch_has_real_route_control")
 if route!=null:
  route.select(0)
  route.item_selected.emit(0)
 check(app.guide.step==3 and app.board.route=="standard","tutorial_route_widget")
 await frames(app)
 capture(app,"v3_dispatch")
 app._close_modal()
 app.ecology.speed=4.0
 app.begin_button.pressed.emit()
 check(app.ecology.running and app.sim.state.turn==0 and app.guide.step==4,"start_does_not_precommit_round")
 app.pause_button.pressed.emit()
 var now=app.ecology.elapsed
 app.ecology.advance(.25)
 check(app.ecology.elapsed==now,"pause_freezes_spatial_simulation")
 app._single_step()
 check(app.ecology.elapsed>now and app.ecology.paused,"single_step_is_bounded")
 app.pause_button.pressed.emit()
 await advance_to(app,8.0)
 check(app.ecology.total_moved>2 and app.sim.state.turn==0,"movement_precedes_accounting")
 await frames(app)
 capture(app,"v3_active")
 await advance_to(app,app.ecology.duration+.1)
 check(not app.ecology.running and app.sim.state.turn==1,"spatial_round_settles_once")
 check(app.ecology.frames.size()>50 and app.sim.state.scene_tracks.size()==roster_n,"trajectories_and_replay_frames_persist")
 var work_count=0
 var safe=true
 for id in app.ecology.actors:
  var a:Dictionary=app.ecology.actors[id]
  safe=safe and app.ecology.layout.walkable(a.position)
  if a.done and a.action=="assigned" and app.board.assignments[id].task!="rest":work_count+=1
 check(safe,"actors_remain_in_walkable_space")
 check(int(app.sim.last_debug.size())>0 and int(app.sim.state.debug_events[-1].outputs.worked)==work_count,"only_completed_jobs_generate_work_output")
 var positions={}
 for id in app.ecology.actors:positions[id]=app.ecology.actors[id].position
 var stock=app.sim.state.stock.duplicate(true)
 app._seek_time(0)
 check(app.ecology.actors.keys().all(func(id):return app.ecology.actors[id].position==positions[id]) and app.sim.state.stock==stock,"replay_cannot_rewrite_live_state")
 app._restore_present()
 app._show_events()
 var lists=widgets(app.modal,"ItemList")
 check(not lists.is_empty() and lists[0].item_count>0,"scene_event_browser_contains_observations")
 if not lists.is_empty() and lists[0].item_count>0:
  lists[0].select(0)
  lists[0].item_selected.emit(0)
 check(app.guide.step==5,"tutorial_observation_from_actual_event_selection")
 await frames(app)
 capture(app,"v3_event")
 var locate_button=app.modal.find_child("LocateEvent",true,false)
 check(locate_button!=null,"event_locate_control_exists")
 if locate_button!=null:locate_button.pressed.emit()
 app._restore_present()
 app._show_graph()
 await frames(app)
 var experience=app.experience_panel
 check(experience!=null and not experience.source_data.is_empty(),"experience_panel_uses_current_resident_sources")
 var graph_nodes:Array=experience.source_data.get("nodes",[]) if experience!=null else []
 check(graph_nodes.any(func(n):return str(n.get("kind","")) in ["self","experience"]) and graph_nodes.any(func(n):return str(n.get("kind",""))=="unknown"),"graph_preserves_testimony_and_unknown")
 check(graph_nodes.all(func(n):return not str(n.get("source","")).is_empty() and not str(n.get("confidence","")).is_empty()),"every_graph_node_has_provenance")
 var leaf_id=""
 for n in graph_nodes:
  if str(n.get("kind",""))=="unknown":
   leaf_id=str(n.get("id",""))
   break
 experience._on_node_picked(leaf_id,"unknown","unknown")
 experience._toggle_sources()
 check(experience.expand_sources,"graph_expands_through_interface_control")
 check(experience.expand_sources and app.guide.step==6,"tutorial_recursive_evidence_expansion")
 check(not app.sim.evidence_graph_for(str(app.selected_id)).has("axes"),"mental_map_is_not_trait_radar")
 await frames(app)
 capture(app,"v3_graph")
 app._close_experience_side()
 app._show_reports()
 lists=widgets(app.modal,"ItemList")
 if not lists.is_empty() and lists[0].item_count>0:
  lists[0].select(0)
  lists[0].item_selected.emit(0)
 var provenance_button=app.modal.find_child("ReportProvenance",true,false)
 check(provenance_button!=null,"report_provenance_control")
 if provenance_button!=null:provenance_button.pressed.emit()
 check(app.guide.step==7,"tutorial_report_from_real_source_check")
 await frames(app)
 capture(app,"v3_reports")
 app._close_modal()
 app.next_button.pressed.emit()
 check(app.guide.completed and app.guide.step==8 and app.sim.state.phase=="planning","all_eight_tutorial_actions_complete")
 # Dedicated acceptance save, never overwrite the player's normal save.
 app.sim.state.tutorial=app.guide.payload()
 var acceptance_dir := OS.get_environment("SHIFT_ACCEPTANCE_SAVE_DIR")
 if acceptance_dir.is_empty():acceptance_dir=OS.get_environment("TEMP")
 var acceptance_save := acceptance_dir.path_join("shift_v3_acceptance_%d.json" % int(Time.get_ticks_usec()))
 var error=app.sim.save_game(acceptance_save)
 check(error==OK,"acceptance_save_written")
 if error==OK:
  var old=app.sim.state.duplicate(true)
  app.sim.state.turn=66
  check(app.sim.load_game(acceptance_save)==OK and int(app.sim.state.turn)==1,"load_restores_round")
  if app.sim.state.stock!=old.stock or str(app.sim.state.rng_state)!=str(old.rng_state):
   print("ACCEPT_SAVE_DIFF ",JSON.stringify({"before_stock":old.stock,"after_stock":app.sim.state.stock,"before_rng":str(old.rng_state),"after_rng":str(app.sim.state.rng_state)}))
  check(app.sim.state.stock==old.stock and str(app.sim.state.rng_state)==str(old.rng_state),"load_restores_stock_and_full_rng")
  check(app.sim.state.scene_frames.size()==old.scene_frames.size() and int(app.sim.state.tutorial.step)==8,"save_preserves_tutorial_and_scene_history")
 for i in range(1,9):
  if app.sim.state.phase=="review":app._next_segment()
  app._begin_segment()
  await advance_to(app,app.ecology.duration+.1)
  check(int(app.sim.state.turn)==i+1,"ui_round_"+str(i+1))
 app.next_button.pressed.emit()
 check(app.sim.state.finished and not str(app.modal_title).is_empty(),"nine_rounds_reach_readable_ending")
 await frames(app)
 capture(app,"v3_ending")
 print("ACCEPT_V3_JSON ",JSON.stringify({"schema":3,"results":results,"failures":failures,"check_count":results.size(),"events":app.ecology.events.size(),"frames":app.ecology.frames.size(),"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name()}))
 var tree=app.get_tree()
 tree.call_deferred("quit",0 if failures.is_empty() else 1)
 app.queue_free()
