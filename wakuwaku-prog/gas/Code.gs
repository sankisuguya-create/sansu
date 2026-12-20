'use strict';
// わくわくプログラミング（3年）：教師が選んだマップを、学級の全員の画面に出す。
// 貼り方・デプロイの手順は wakuwaku-prog/gas/README.md。
// ファイル：Code.gs（これ）／index（wakuwaku-prog/index.html をそのまま）／teacher（gas/teacher.html）
// 3つのファイルの間のやりとりの形を変えたら WK_API を上げ、index.html の WK_CHILD_API と
// teacher.html の WANT_API も同じ値にする（gas-javascript-notes.md §4）。

var WK_API = 1;
var STATE_KEY = 'wk_state';
var PERF_SLOTS = 8;
var CACHE_SEC = 21600; // CacheService の上限（6時間）
var STAGES = [1, 2, 3, 4, 5, 6];
var SLOTS = ['own', 'a', 'i'];

function doGet(e) {
  var p = (e && e.parameter) || {};
  if (p.v === 't') {
    if (!isTeacher_()) {
      return HtmlService.createHtmlOutput(
        '<p style="font:16px sans-serif;padding:24px">このページは、デプロイした教師のアカウントで開いてください。</p>')
        .setTitle('わくわくプログラミング（教師）');
    }
    return HtmlService.createHtmlOutputFromFile('teacher')
      .setTitle('わくわくプログラミング（教師）')
      .addMetaTag('viewport', 'width=device-width, initial-scale=1');
  }
  return HtmlService.createHtmlOutputFromFile('index')
    .setTitle('わくわくプログラミング')
    .addMetaTag('viewport', 'width=device-width, initial-scale=1');
}

// ---------- 児童の画面が6〜9秒ごとに呼ぶ（鍵を取らない・キャッシュを1回読むだけ） ----------
function wkState() {
  var t0 = Date.now();
  var slot = 'wk_perf_' + Math.floor(Math.random() * PERF_SLOTS);
  var c = CacheService.getScriptCache();
  var got = c.getAll([STATE_KEY, slot]);
  var s = got[STATE_KEY] || loadState_(c);
  perfAdd_(c, slot, got[slot], 'state', Date.now() - t0);
  return s;
}

// ---------- 教師の画面から ----------
function wkSet(stage, slotName) {
  var t0 = Date.now();
  if (!isTeacher_()) throw new Error('教師のアカウントで開いてください');
  stage = Number(stage);
  if (STAGES.indexOf(stage) < 0) throw new Error('マップの番号が正しくありません: ' + stage);
  if (SLOTS.indexOf(slotName) < 0) throw new Error('②のプログラムの指定が正しくありません: ' + slotName);
  var s = JSON.stringify({ stage: stage, slot: slotName, v: Date.now(), api: WK_API });
  PropertiesService.getScriptProperties().setProperty(STATE_KEY, s);
  var c = CacheService.getScriptCache();
  c.put(STATE_KEY, s, CACHE_SEC);
  var k = 'wk_perf_' + Math.floor(Math.random() * PERF_SLOTS);
  perfAdd_(c, k, c.get(k), 'set', Date.now() - t0);
  return s;
}

function wkInfo() {
  if (!isTeacher_()) throw new Error('教師のアカウントで開いてください');
  var c = CacheService.getScriptCache();
  var childApi = null;
  try {
    var m = HtmlService.createHtmlOutputFromFile('index').getContent().match(/WK_CHILD_API\s*=\s*(\d+)/);
    childApi = m ? Number(m[1]) : 0;
  } catch (err) {
    childApi = -1;
  }
  return {
    state: c.get(STATE_KEY) || loadState_(c),
    url: ScriptApp.getService().getUrl(),
    api: WK_API,
    childApi: childApi,
    perf: perfAll_(c)
  };
}

// 負荷の試験用。児童の問い合わせと同じ読み方をし、処理時間の記録には数えない。
function wkProbe() {
  var t0 = Date.now();
  if (!isTeacher_()) throw new Error('教師のアカウントで開いてください');
  var c = CacheService.getScriptCache();
  var got = c.getAll([STATE_KEY]);
  var s = got[STATE_KEY] || loadState_(c);
  return { s: s, ms: Date.now() - t0 };
}

function wkPerfReset() {
  if (!isTeacher_()) throw new Error('教師のアカウントで開いてください');
  var keys = [];
  for (var i = 0; i < PERF_SLOTS; i++) keys.push('wk_perf_' + i);
  CacheService.getScriptCache().removeAll(keys);
  return true;
}

// エディタから実行する：キャッシュを捨てる（スクリプト プロパティを直接書き換えた時）。
// 結果は実行ログに出る。スプレッドシートは使わない。
function forgetCache() {
  if (!isOwner_()) throw new Error('エディタから実行してください');
  CacheService.getScriptCache().remove(STATE_KEY);
  console.log('キャッシュを捨てました。いまの状態：' + loadState_(CacheService.getScriptCache()));
}

// ---------- 中身 ----------
function loadState_(c) {
  var s = PropertiesService.getScriptProperties().getProperty(STATE_KEY)
    || JSON.stringify({ stage: 1, slot: 'own', v: 0, api: WK_API });
  c.put(STATE_KEY, s, CACHE_SEC);
  return s;
}

// 教師＝デプロイした人（自分として実行なので getEffectiveUser が所有者）。
// ほかの教師を足す時は、スクリプト プロパティ TEACHERS に メール か @ドメイン を「,」区切りで書く。
function isTeacher_() {
  var me = String(Session.getActiveUser().getEmail() || '').toLowerCase();
  if (!me) return false;
  var owner = String(Session.getEffectiveUser().getEmail() || '').toLowerCase();
  if (me === owner) return true;
  var dom = '@' + me.split('@')[1];
  var list = String(PropertiesService.getScriptProperties().getProperty('TEACHERS') || '')
    .toLowerCase().split(/[\s,]+/).filter(function (x) { return x; });
  return list.some(function (x) { return x === me || x === dom; });
}

function isOwner_() {
  var me = String(Session.getActiveUser().getEmail() || '').toLowerCase();
  return !!me && me === String(Session.getEffectiveUser().getEmail() || '').toLowerCase();
}

// 処理時間の記録：置き場を8つに散らし、読んで足して書く（同時に書くと少し数え落とすが、目安には足りる）。
function perfAdd_(c, key, raw, op, ms) {
  try {
    var o = raw ? JSON.parse(raw) : {};
    var r = o[op] || [0, 0, 0];
    r[0] += 1;
    r[1] += ms;
    if (ms > r[2]) r[2] = ms;
    o[op] = r;
    c.put(key, JSON.stringify(o), CACHE_SEC);
  } catch (err) {
    // 記録の失敗で本来の処理を止めない
  }
}

function perfAll_(c) {
  var keys = [];
  for (var i = 0; i < PERF_SLOTS; i++) keys.push('wk_perf_' + i);
  var all = c.getAll(keys);
  var sum = {};
  keys.forEach(function (k) {
    if (!all[k]) return;
    var o = JSON.parse(all[k]);
    Object.keys(o).forEach(function (op) {
      var r = sum[op] || [0, 0, 0];
      r[0] += o[op][0];
      r[1] += o[op][1];
      r[2] = Math.max(r[2], o[op][2]);
      sum[op] = r;
    });
  });
  return sum;
}
