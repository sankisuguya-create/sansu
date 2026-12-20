// 角チップ・角のみぞ板・まわり台（3年「三角形」2. 角 ／ 4年「角の大きさ」の前段）
// 目的：角の大きさは「2本の辺のひらき」で決まり、辺の長さ・板の広さには関係しないことを、
//       児童が自分の手で確かめる。長いチップと短いチップが同じみぞにぴったり入る、
//       長さの違うチップでも12枚で一回りする、の2つが中心の体験。
// 書き出し：openscad -D 'part="board"' -o stl/board.stl kaku-chip.scad
//   part = "chip_short" | "chip_long" | "chip_right_short" | "chip_right_long" | "board" | "tray" | "preview"
// 寸法の単位は mm。印刷機は Bambu Lab P1S（ノズル0.4mm）を想定。

part = "preview";

/* [角チップ] */
chip_angle = 30;    // 中心角。12枚で360°。三角定規の30°と同じ
r_short    = 22;    // 短いチップの半径
r_long     = 50;    // 長いチップの半径（短いの約2.3倍。差がはっきり見える比）
chip_t     = 3;     // 厚さ
tip_r      = 3.5;   // 先を丸く切り落とす半径（先が折れない・指に刺さらない）
foot       = 0.3;   // 1層目を内側に寄せる量（印刷の1層目のはみ出しで角がずれないように）
corner_r   = 0.8;   // 外側の角の丸み
// 直角チップ：中心角90°（30°チップ3枚分）。長短1枚ずつ。色は同じ長さの30°チップと同じにする
right_angle= 90;
mark_w     = 1.0;   // 直角のしるし（2年で習う「直角の記号」）の線の太さ
mark_d     = 0.6;   // しるしの深さ

/* [角のみぞ板] */
board_w    = 150;
board_h    = 76;
board_t    = 4;     // チップ（3mm）より厚く、三角定規も机に置いたまま差し込める
notch_d    = 18;    // みぞの深さ（上の辺）
clr        = 0.15;  // みぞのすき間（辺に垂直）。同じ角なら、すき間があっても辺どうしは平行にそろう
relief_r   = 1.6;   // みぞの奥の逃げ穴（とがった三角定規の角が奥まで入る）
label_size = 7;
label_depth= 0.8;
font_ja    = "Noto Sans CJK JP:style=Bold";
// [ラベル, 角度, 深さ]。度の数字は3年では出さないので、板には ひらがなだけを彫る。
top_notches    = [["あ",30,notch_d],["い",45,notch_d],["う",60,notch_d],["え",90,notch_d]];
bottom_notches = [["お",35,notch_d],["か",120,11]];

/* [まわり台] */
tray_floor = 1.6;
tray_t     = 4;
tray_rim   = 3;
tray_clr   = 0.6;

$fn = 160;

// ---------- 角チップ ----------
module sector2d(r, a, r0) {
  // 中心を頂点とする角 a の扇形（半径 r0 より内側は切り落とす）
  difference() {
    polygon(concat([[0,0]], [for (i=[0:60]) r*[cos(a*i/60), sin(a*i/60)]]));
    circle(r=r0);
  }
}
module chip2d(r, a=chip_angle) { offset(r=corner_r) offset(delta=-corner_r) sector2d(r, a, tip_r); }
module chip(r, a=chip_angle) {
  linear_extrude(0.4) offset(delta=-foot) chip2d(r, a);
  translate([0,0,0.4]) linear_extrude(chip_t-0.4) chip2d(r, a);
}
// 直角チップ。上の面に直角の記号（頂点の内側の小さな正方形の2辺）を彫る
module right_chip(r) {
  m = r > 30 ? 10 : 7.5;   // 記号の正方形の一辺
  difference() {
    chip(r, right_angle);
    translate([0,0,chip_t-mark_d]) linear_extrude(mark_d+0.1) {
      translate([m-mark_w/2, 1.6]) square([mark_w, m-1.6+mark_w/2]);
      translate([1.6, m-mark_w/2]) square([m-1.6+mark_w/2, mark_w]);
    }
  }
}

// ---------- 角のみぞ板 ----------
module notch2d(a, d, top=true) {
  // 辺から深さ d の V みぞ。頂点は板の内側
  w = (d+2)*tan(a/2);
  s = top ? 1 : -1;
  apex = [0, s*(board_h/2 - d)];
  offset(delta=clr) polygon([apex, [-w, s*(board_h/2+2)], [w, s*(board_h/2+2)]]);
  translate(apex) circle(r=relief_r);
}
function xs(list, gap) =
  let(ws=[for (n=list) 2*n[2]*tan(n[1]/2)], tot=sum(ws)+gap*(len(list)-1))
  [for (i=[0:len(list)-1]) -tot/2 + sum_to(ws,i) + gap*i + ws[i]/2];
function sum(v, i=0) = i >= len(v) ? 0 : v[i] + sum(v, i+1);
function sum_to(v,i) = i==0 ? 0 : v[i-1] + sum_to(v,i-1);

module board2d() {
  tx = xs(top_notches, 12);
  bx = xs(bottom_notches, 30);
  difference() {
    offset(r=4) square([board_w-8, board_h-8], center=true);
    for (i=[0:len(top_notches)-1])    translate([tx[i],0]) notch2d(top_notches[i][1], top_notches[i][2], true);
    for (i=[0:len(bottom_notches)-1]) translate([bx[i],0]) notch2d(bottom_notches[i][1], bottom_notches[i][2], false);
  }
}
module board_labels() {
  tx = xs(top_notches, 12);
  bx = xs(bottom_notches, 30);
  for (i=[0:len(top_notches)-1]) {
    y = board_h/2 - top_notches[i][2] - 9;
    translate([tx[i], y]) text(top_notches[i][0], size=label_size, font=font_ja, halign="center", valign="center");
    if (top_notches[i][1]==90)
      translate([tx[i], y-9]) text("直角", size=5, font=font_ja, halign="center", valign="center");
  }
  for (i=[0:len(bottom_notches)-1]) {
    y = -board_h/2 + bottom_notches[i][2] + 9;
    translate([bx[i], y]) text(bottom_notches[i][0], size=label_size, font=font_ja, halign="center", valign="center");
  }
}
module board() {
  difference() {
    linear_extrude(board_t) board2d();
    translate([0,0,board_t-label_depth]) linear_extrude(label_depth+0.1) board_labels();
  }
}

// ---------- まわり台 ----------
// 長いチップも短いチップも、頂点を中心の軸に当てて並べる。12枚で一回り。
// 「はじめ」の線から並べ始める（4年の分度器で 0 の線から数える動作の前ぶれ）。
module tray() {
  R_in  = r_long + tray_clr;
  R_out = R_in + tray_rim;
  hub_r = tip_r - 0.3;
  difference() {
    cylinder(r=R_out, h=tray_t);
    translate([0,0,tray_floor]) cylinder(r=R_in, h=tray_t);
    // はじめの線（床に彫る）と、縁の切れ目
    translate([hub_r, -0.6, tray_floor-0.6]) cube([R_in, 1.2, 1]);
    translate([R_in-1, -1.5, tray_t-1.2]) cube([tray_rim+2, 3, 2]);
    translate([R_in*0.62, -2.2, tray_floor-0.6])
      linear_extrude(1) text("はじめ", size=5, font=font_ja, halign="center", valign="top");
  }
  cylinder(r=hub_r, h=tray_floor+chip_t);
}

// ---------- 出力 ----------
if (part=="chip_short") chip(r_short);
else if (part=="chip_long") chip(r_long);
else if (part=="chip_right_short") right_chip(r_short);
else if (part=="chip_right_long") right_chip(r_long);
else if (part=="board") board();
else if (part=="tray") tray();
else if (part=="tray_demo") {
  // 確かめ用：長い直角・長い30°3枚・短い直角・短い30°3枚で一回り（印刷しない）
  tray();
  translate([0,0,tray_floor]) {
    color("SteelBlue") right_chip(r_long);
    for (i=[3:5])  rotate(i*chip_angle) color("SteelBlue") chip(r_long);
    rotate(180) color("Orange") right_chip(r_short);
    for (i=[9:11]) rotate(i*chip_angle) color("Orange") chip(r_short);
  }
}
else {
  board();
  translate([0, -board_h/2 - 70, 0]) tray();
  translate([-board_w/2+10, board_h/2+8, 0]) chip(r_short);
  translate([-board_w/2+40, board_h/2+8, 0]) chip(r_long);
  translate([-board_w/2+100, board_h/2+8, 0]) right_chip(r_short);
  translate([-board_w/2+130, board_h/2+8, 0]) right_chip(r_long);
}
