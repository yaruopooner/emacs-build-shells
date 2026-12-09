
# Table of Contents

1.  [What's New?](#org93f711f)
    1.  [2026-12-07（開発中・未リリース）](#org75e605c)
    2.  [2026-12-05（開発中・未リリース）](#orgde2041c)
    3.  [2026-12-02（開発中・未リリース）](#orgdbf5319)
    4.  [2026-11-19（開発中・未リリース）](#org71735a2)
    5.  [2026-11-12（開発中・未リリース）：MSYS2環境構築部の大改修](#orgcb91105)
    6.  [2026-11-11](#org4751467)
    7.  [2022-04-10 was released](#orga2ab040)
    8.  [2021-04-30 was released](#org2d84b58)
    9.  [2020-08-26 was released](#orgf2cc2b5)
    10. [2019-09-18 was released](#org71722c8)
    11. [2019-05-02 was released](#orgad9c189)
    12. [2018-06-01 was released](#org33179d8)
    13. [2017-01-07 was released](#org3f899d9)
    14. [2016-10-23 was released](#org75a1cfb)
2.  [全フェーズの実行](#orgc04d0af)
    1.  [MSYS2 bootstrap](#orgcc67668)
        1.  [実行](#orgf7ed9ee)
        2.  [設定と作業フォルダ](#orgab10484)
        3.  [更新と導入](#orgcda7c5c)
        4.  [旧設定からの移行](#orgd9ae9b8)
        5.  [検証](#org6dbab71)
    2.  [Emacs の取得とビルド](#org246d6d3)
3.  [ビルド済み Emacs の初期設定](#org6161a97)



<a id="org93f711f"></a>

# What's New?


<a id="org75e605c"></a>

## 2026-12-07（開発中・未リリース）

-   Lisp のネイティブコンパイルでエラーが出た場合の再試行手順を追記


<a id="orgde2041c"></a>

## 2026-12-05（開発中・未リリース）

-   MSYS2 の構築から Emacs の配布物作成まで順に実行する `build-all.sh` と `build-all.ps1` を追加
-   非対応となった旧MSYS2取得設定のサンプル2件と、未使用の `build-shells/start.options` を削除。  
    取得設定は `config/msys2.conf` を使用


<a id="orgdbf5319"></a>

## 2026-12-02（開発中・未リリース）

-   UCRT64 環境構築の完了後に、Emacs のソース取得・ビルド・成果物作成を実行する独立した入口を追加
-   Emacs のビルド設定を `config/emacs-build.conf` に配置


<a id="org71735a2"></a>

## 2026-11-19（開発中・未リリース）

-   Bash入口からPowerShellへの委譲を廃止し、Bashで取得・展開・再起動まで制御する構成へ変更
-   設定解析・ログ・状態管理を共通処理へ、Windows固有処理をCygwin専用アダプターへ分離。  
    Ubuntu等のネイティブ環境構築は今後の対応範囲とする
-   必須のUCRT64用pkgconfを明示し、toolchainグループの構成変更によるpkg-configの導入漏れを修正
-   PowerShellでのUTF-8読取り・ログ保存とBashのUTF-8ロケール設定を整え、日本語の文字化けを修正
-   Windows標準curlの誤選択と、wgetで取得したSFXの実行権限不足を修正
-   新規構築、日本語ロケールでの再実行、実際のコア更新・Shell終了・再起動を実機確認し、静的検査と回帰テストを追加
-   関数間・処理ブロック間の空行とPowerShellの条件分岐・foreachの整形を統一し、AGENTS.mdにルールを記載
-   READMEの過去の修正履歴を復元し、現在の手順と併せて保持


<a id="orgcb91105"></a>

## 2026-11-12（開発中・未リリース）：MSYS2環境構築部の大改修

-   Windows x64の既定開発環境をUCRT64へ移行し、MSYS2公式の自己展開型SFXを使う取得・展開処理へ変更
-   MSYS2取得設定をconfig/msys2.conf、パッケージ一覧をconfig/msys2-packages.confへ分離。  
    旧options設定からの移行手順を記載
-   作業ルートの既定値を.work/とし、取得物・環境・状態・ログ・一時ファイルを分離。  
    設定・引数による作業場所の変更に対応
-   任意のSHA-256照合、管理外ディレクトリの保護、排他制御、失敗時の停止・ログ、再実行時の安全性を整備
-   完全システム更新と、外側のプロセスによるコア更新後の再起動制御を追加。  
    状態とpacmanのトランザクション記録で更新結果を確認
-   更新・パッケージ導入・UCRT64検証をMSYS2内の共通Bash処理へ集約し、ビルド依存パッケージとGCCの実体・ターゲットを検証
-   ShellスクリプトをBash専用へ統一し、実行ごとの入力固定、静的検査・オフラインテスト・Windows実機検証を整備
-   環境構築とEmacsビルドを分離。  
    今回の標準経路は環境検証で停止し、Emacsソース・IMEパッチの取得、ビルド、成果物作成には進まない


<a id="org4751467"></a>

## 2026-11-11

-   大規模改修に伴いAIコーディングによる補助を導入


<a id="orga2ab040"></a>

## 2022-04-10 was released

-   Emacs 28.1 ビルド確認
-   ビルドに必要なツールチェインのファイルパスを更新


<a id="org2d84b58"></a>

## 2021-04-30 was released

-   Emacs 27.2 ビルド確認
-   ビルドに必要なツールチェインのファイルパスを更新


<a id="orgf2cc2b5"></a>

## 2020-08-26 was released

-   Emacs 27.1 ビルド確認
-   ソース取得のデフォルトをgithubに変更
-   ビルドに必要なツールチェインのファイルパスを更新
-   その他必要な微修正


<a id="org71722c8"></a>

## 2019-09-18 was released

-   Emacs 26.3 ビルド確認
-   ビルドに必要なツールチェインのファイルパスを更新


<a id="orgad9c189"></a>

## 2019-05-02 was released

-   Emacs 26.2 ビルド確認
-   start.sh の標準出力を処理と同時に表示するように修正
-   ビルドに必要なツールチェインのファイルパスを更新


<a id="org33179d8"></a>

## 2018-06-01 was released

-   Emacs 26.1 ビルド確認
-   IMEパッチ対応(26.1 rc1)
-   ビルドに必要なツールチェインのファイルパスを更新


<a id="org3f899d9"></a>

## 2017-01-07 was released

-   emacsリポジトリからのビルド対応
-   ビルドに必要なツールチェインのファイルパスを更新


<a id="org75a1cfb"></a>

## 2016-10-23 was released

-   初回リリース


<a id="orgc04d0af"></a>

# 全フェーズの実行

リポジトリのルートから、MSYS2 の環境構築、Emacs の取得・ビルド、配布物の作成までを1コマンドで実行できます。  

Cygwin Bash では `bash ./build-all.sh` 、Windows PowerShell では次のコマンドで実行します。  

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\build-all.ps1

bootstrap が成功すると、その実行で検証した UCRT64 環境で `build-shells/build-emacs.sh` を起動します。  
Emacs の設定は `config/emacs-build.conf` を使用します。  
bootstrap の設定ファイルと作業先は Bash の `--config` ・ `--work-root` 、PowerShell の `-ConfigFile` ・ `-WorkRoot` で指定できます。  
失敗時はフェーズ名を表示し、その終了コードを返します。  

build-all は、以下の「MSYS2 bootstrap」と「Emacs の取得とビルド」を順に実行します。  
各フェーズを個別に実行する場合も、この順に進めてください。  


<a id="orgcc67668"></a>

## MSYS2 bootstrap

Windows 10/11 x64 用の UCRT64 開発環境を構築します。  
このフェーズでは Emacs ソース・IME パッチの取得、configure、ビルド、インストール、DLL 収集、アーカイブ作成は行いません。  


<a id="orgf7ed9ee"></a>

### 実行

Windows PowerShell 5.1 から実行します。  
Git、Cygwin、展開ツールの事前導入は不要です。  
リポジトリのファイル一式はあらかじめ配置してください。  
恒久的な実行ポリシー変更は不要です。  

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-msys2.ps1

Cygwin の Bash からも実行できます。  

    bash ./install-msys2.sh

Bash入口はPowerShellを呼び出さず、取得・展開・再起動までBashだけで制御します。  
設定解析・ログ・状態管理は `build-shells/bootstrap-common.sh` 、Windowsパス変換・SFX実行・MSYS2起動は `build-shells/host/cygwin.sh` に分離しています。  
MSYS2内の更新・パッケージ導入・検証は、PowerShell入口と共通の `setup-msys2.sh` を使用します。  

Cygwin側にはBash 4.3以降、GNU coreutils、sed、awk、flock、curlまたはwgetが必要です。  
PowerShell入口は従来どおりWindows PowerShell 5.1だけで起動できます。  

Ubuntu等のLinuxでは `--help` と `--validate-config` を実行できます。  
通常実行は未対応であることを明示し、作業フォルダを作らず終了します。  
Linuxネイティブの環境構築・aptによる導入は将来の別フェーズです。  
Linux上でWindows用SFXやPowerShellを起動する実装は含めていません。  


<a id="orgab10484"></a>

### 設定と作業フォルダ

既定設定は `config/msys2.conf` です。  
リテラルの `KEY=VALUE` を記述します。  
空行・行頭コメント・CRLF を許可します。  
引用符、変数展開、コマンド置換は処理しません。  
未知キー、重複キー、不正値はエラーになります。  

<table border="2" cellspacing="0" cellpadding="6" rules="groups" frame="hsides">


<colgroup>
<col  class="org-left" />

<col  class="org-left" />
</colgroup>
<thead>
<tr>
<th scope="col" class="org-left">キー</th>
<th scope="col" class="org-left">既定値・意味</th>
</tr>
</thead>

<tbody>
<tr>
<td class="org-left">WORK_ROOT</td>
<td class="org-left"><code>.work</code></td>
</tr>


<tr>
<td class="org-left">MSYS2_ARCHIVE_URL</td>
<td class="org-left">公式 GitHub nightly の自己展開型 SFX。</td>
</tr>


<tr>
<td class="org-left">&#xa0;</td>
<td class="org-left">固定版への変更も可能</td>
</tr>


<tr>
<td class="org-left">MSYS2_ARCHIVE_FILE</td>
<td class="org-left"><code>msys2-base-x86_64-latest.sfx.exe</code></td>
</tr>


<tr>
<td class="org-left">MSYS2_ARCHIVE_SHA256</td>
<td class="org-left">空なら警告。</td>
</tr>


<tr>
<td class="org-left">&#xa0;</td>
<td class="org-left">指定時は必ず SHA-256 照合</td>
</tr>


<tr>
<td class="org-left">MSYS2_ENVIRONMENT</td>
<td class="org-left"><code>UCRT64</code> のみ</td>
</tr>


<tr>
<td class="org-left">MSYS2_UPDATE_MAX_RESTARTS</td>
<td class="org-left"><code>4</code> （0〜100）</td>
</tr>


<tr>
<td class="org-left">DOWNLOAD_CACHE_DIR</td>
<td class="org-left">省略時は作業ルート配下の <code>downloads</code></td>
</tr>


<tr>
<td class="org-left">MSYS2_INSTALL_DIR</td>
<td class="org-left">省略時は作業ルート配下の <code>msys64</code></td>
</tr>
</tbody>
</table>

URL は認証情報・クエリ・フラグメントを含まない HTTPS に限定します。  
最新版エイリアスを SHA 未指定で新規展開する場合は再取得します。  
再現性が必要なら固定版 URL と SHA-256 を指定してください。  
取得物の出所確認は HTTPS に依存し、SHA 未指定ではハッシュによる真正性を保証しません。  

既定の生成物はすべて Git 管理外の `.work/` に置きます。  

    .work/
      downloads/    配布物
      msys64/       永続的な MSYS2 本体
      state/        実行状態・排他ロック
      logs/         実行 ID ごとのログ
      tmp/          一時展開・失敗時の診断用ファイル

別設定ファイル・作業ルートを指定できます。  

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-msys2.ps1 -ConfigFile config\local.conf -WorkRoot D:\emacs-work

    bash ./install-msys2.sh --config config/local.conf --work-root D:/emacs-work

優先順位は引数、conf指定設定、既定値です。  
設定ファイルは1ファイルだけ読みます。  
相対パスは設定ファイルの置き場所や実行時ディレクトリに関係なくリポジトリルート基準です。  
明示した取得先・展開先は作業ルートより優先されます。  
Bash入口ではPOSIX形式のパスを使用でき、Cygwin専用アダプターはWindows形式の絶対パスも受け付けます。  
PowerShell入口と共用する設定ファイルの絶対パスにはWindows形式を使用してください。  
Bashの設定確認結果に出るパスはPOSIX形式です。  

作業ルートを変更しても旧環境は移動・削除しません。  
管理情報のない既存の展開先は拒否します。  
管理済みの環境は再利用し、毎回更新状態とパッケージを確認します。  
失敗した一時展開領域は診断用に残します。  
別パスを使用する場合、その生成物を誤って Git に追加しないようにしてください。  


<a id="orgcda7c5c"></a>

### 更新と導入

初回起動 → `pacman -Suy --noconfirm` → 必要なコア更新後の再起動 → 完全更新の収束確認 → パッケージ導入 → UCRT64 検証、の順に実行します。  
コア更新で終了した Shell 内では後続処理を続けません。  
外側で終了を待ち、新しい Bash を起動します。  

コア更新による終了は実行状態と pacman の新しいトランザクション記録で確認します。  
不明な終了、更新・署名・通信障害、ロック競合は非ゼロ終了します。  
再起動上限と更新パス上限により無限ループを防ぎます。  
ロックファイルを自動削除しません。  
他の対象 MSYS2 端末・プロセスは事前に閉じてください。  

パッケージは `config/msys2-packages.conf` の Bash 配列で管理します。  
このファイルは信頼するコードとして source されます。  

<table border="2" cellspacing="0" cellpadding="6" rules="groups" frame="hsides">


<colgroup>
<col  class="org-left" />

<col  class="org-left" />
</colgroup>
<thead>
<tr>
<th scope="col" class="org-left">配列</th>
<th scope="col" class="org-left">内容・用途</th>
</tr>
</thead>

<tbody>
<tr>
<td class="org-left"><code>MSYS_PACKAGES</code></td>
<td class="org-left">MSYS 側の作業ツール。 <code>base-devel</code> 、 <code>git</code> 、 <code>patch</code> 、Autoconf、Automake など</td>
</tr>


<tr>
<td class="org-left"><code>UCRT64_PACKAGES</code></td>
<td class="org-left">UCRT64 側のツールチェーンとライブラリ。GCC、pkgconf、libgccjit、Tree-sitter、画像ライブラリなど</td>
</tr>
</tbody>
</table>

両方の配列が導入対象です。追加するパッケージ名やグループ名は、用途に合う配列へ記載してください。  
パッケージ名・グループを実行時の同期 DB で確認してから `--needed --noconfirm` で導入します。  
導入済みの最新パッケージは再インストールしません。  

MSYSTEM、MINGW\_PREFIX、MINGW\_PACKAGE\_PREFIX、必要コマンド、GCC の実パス・所有パッケージ・ターゲットを検証します。  
GCC と pkg-config は `/ucrt64/bin` のものを使います。  
Emacs の将来の各版・機能のビルド成功は、このフェーズの保証対象外です。  

`build-shells/start.sh` は旧来の連続ビルドを実行しません。  
自動更新・再起動には外側のインストーラーを使用してください。  


<a id="orgd9ae9b8"></a>

### 旧設定からの移行

旧options形式のMSYS2取得設定は非対応です。  
`install-msys2.ps1.options.sample` と `install-msys2.sh.options.sample` は削除しました。  
今後は `config/msys2.conf` を使用してください。  
未使用の `build-shells/start.options` も削除しました。  
プロキシは実行元の環境変数で設定してください。  

`install-msys2.ps1.options` 、 `install-msys2.sh.options` 、 `setup-msys2.options` 、 `start.options` は実行しません。  
取得設定は `config/msys2.conf` 、追加パッケージは `config/msys2-packages.conf` へ移してください。  
旧 `MSYS2_ARCHIVE_URI` は `MSYS2_ARCHIVE_URL` に相当します。  
旧 tar.xz 配布物と MINGW32/MINGW64 の指定は今回の入口では対応しません。  

プロキシは実行環境の設定を使用してください。  
ログに環境変数全体は出力せず、外部ツール出力中の URL は伏せます。  
ビルドの起動手順は [Emacs の取得とビルド](#org246d6d3) を参照してください。  


<a id="org6dbab71"></a>

### 検証

設定だけを検査するPowerShellの `-ValidateConfig` とBashの `--validate-config` は、フォルダ作成・ダウンロード・更新を行いません。  

    powershell.exe -NoProfile -File .\install-msys2.ps1 -ValidateConfig
    powershell.exe -NoProfile -File .\tests\bootstrap-config.ps1
    powershell.exe -NoProfile -File .\tests\bootstrap-restarts.ps1

    bash tests/bootstrap-shell.sh
    bash tests/bootstrap-worker.sh
    bash -n install-msys2.sh
    bash -n build-shells/setup-msys2.sh

`tests/bootstrap-shell.sh` はPowerShellやWindowsの配置に依存しない共通処理のオフラインテストです。  
設定解析、Linux判定時の停止、再実行、ハッシュ、状態管理、再起動を検証します。  
`tests/bootstrap-worker.sh` はMSYS2用ワーカーのテストです。  

Cygwin固有の実機確認は別ファイルに分離しています。  
構築済みMSYS2と取得済みの公式SFXを指定し、展開・パス変換・日本語出力・終了コードを確認します。  
パッケージ更新やダウンロードは行いません。  

    bash tests/bootstrap-cygwin.sh .work/msys64 .work/downloads/msys2-base-x86_64-latest.sfx.exe

完全な受入には、素の Windows、Cygwin、新規構築、再実行、コア更新あり・なしを実機で確認してください。  
ログは `.work/logs/` と MSYS2 内の `var/log/pacman.log` に残ります。  


<a id="org246d6d3"></a>

## Emacs の取得とビルド

Bootstrap が成功したら、構築した MSYS2 の `ucrt64.exe` で UCRT64 ログインシェルを開き、リポジトリのルートで実行します。  

    bash build-shells/build-emacs.sh

既定の設定では Git リポジトリから GNU Emacs 31.1 のタグを取得します。  
アーカイブ方式では HTTPS で取得し、GNU キーリングで分離署名を検証します。  
ビルドには UCRT64 の GCC と pkg-config を使用します。  
Emacs 31.1 には UCRT64 の Tree-sitter と TIFF の DLL 名を認識する互換パッチを適用します。  

既定の設定ファイルは `config/emacs-build.conf` です。  
別の設定を使う場合はこのファイルをコピーして編集し、そのパスを第1引数に渡してください。  
設定は信頼できる Bash ファイルを指定します。  

<table border="2" cellspacing="0" cellpadding="6" rules="groups" frame="hsides">


<colgroup>
<col  class="org-left" />

<col  class="org-left" />
</colgroup>
<thead>
<tr>
<th scope="col" class="org-left">キー</th>
<th scope="col" class="org-left">既定値・意味</th>
</tr>
</thead>

<tbody>
<tr>
<td class="org-left"><code>BUILD_FROM</code></td>
<td class="org-left"><code>repository</code> は Git から取得。 <code>archive</code> は署名付きアーカイブから取得</td>
</tr>


<tr>
<td class="org-left"><code>EMACS_GIT_REPOSITORY</code></td>
<td class="org-left">Git の取得元。既定は <code>https://github.com/emacs-mirror/emacs.git</code></td>
</tr>


<tr>
<td class="org-left"><code>EMACS_CHECKOUT_TAG</code></td>
<td class="org-left">Git の取得タグ。既定は <code>emacs-31.1</code></td>
</tr>


<tr>
<td class="org-left"><code>EMACS_CHECKOUT_BRANCH</code></td>
<td class="org-left">Git の取得ブランチ。使う場合はタグを空にする</td>
</tr>


<tr>
<td class="org-left"><code>EMACS_ARCHIVE_URI</code></td>
<td class="org-left">アーカイブ方式の HTTPS URL。省略時は GNU 公式の Emacs 31.1 アーカイブ</td>
</tr>


<tr>
<td class="org-left"><code>EMACS_PATCH_URI</code></td>
<td class="org-left">追加パッチの HTTPS URL。省略時は追加パッチなし</td>
</tr>


<tr>
<td class="org-left"><code>EMACS_PATCH_STRIP</code></td>
<td class="org-left"><code>patch -p</code> で除く先頭パス要素の数。省略時は <code>0</code></td>
</tr>


<tr>
<td class="org-left"><code>BUILD_WORK_DIR</code></td>
<td class="org-left">ビルド作業先。既定は <code>.work/emacs/</code> 。相対指定は実行時のディレクトリ基準。build-all の作業ルート指定が優先</td>
</tr>


<tr>
<td class="org-left"><code>ADDITIONAL_CFLAGS</code></td>
<td class="org-left">C コンパイラのフラグ。既定は <code>-O2</code></td>
</tr>


<tr>
<td class="org-left"><code>ADDITIONAL_CONFIGURE_OPTIONS</code></td>
<td class="org-left">configure に渡す Bash 配列。配布設定では <code>--with-native-compilation=aot</code> を追加</td>
</tr>


<tr>
<td class="org-left"><code>ADDITIONAL_MAKE_OPTIONS</code></td>
<td class="org-left">make に渡す Bash 配列。既定は <code>-j4</code></td>
</tr>
</tbody>
</table>

Git 方式ではタグとブランチのいずれか一方を指定してください。  

並列ビルド中に `ELC+ELN` や `ELN` の処理でエラーが出た場合は、 `config/emacs-build.conf` の設定を次のように変更し、1ジョブでビルドし直してください。  

    ADDITIONAL_MAKE_OPTIONS=(-j1)

実行ごとに `.work/emacs/` 以下に作業ディレクトリを作成します。  
成功時はインストール先と配布用の `tar.gz` のパスを表示します。  
失敗した場合は、冒頭に表示された作業ディレクトリで取得物や `source/config.log` を確認できます。  


<a id="org6161a97"></a>

# ビルド済み Emacs の初期設定

既定の設定でビルドした Emacs 31.1 は、ネイティブコンパイルが有効です。  
ビルド時に `--with-native-compilation=aot` を指定し、配布物に `gccjit/ucrt64/` を同梱します。  

展開した Emacs を初めて起動する前に、ユーザーの Emacs 設定ディレクトリに `.emacs.d/early-init.el` を配置し、以下を記述してください。  
既に `early-init.el` がある場合は、既存のファイルに追記してください。  
起動時の非同期ネイティブコンパイルでも同梱の GCC のツールとライブラリを参照できるよう、設定を早期に読み込ませるためです。  
この例は Windows 版 Emacs 31.1 と、同梱の GCC 16.2.0 を対象とします。  

    (when (and (eq system-type 'windows-nt)
               (version= emacs-version "31.1"))
      (let* ((ucrt (expand-file-name "../gccjit/ucrt64/" invocation-directory))
             (gcc-dir (expand-file-name "lib/gcc/x86_64-w64-mingw32/16.2.0/" ucrt))
             (tool-dir (expand-file-name "x86_64-w64-mingw32/bin/" ucrt))
             (lib-dir (expand-file-name "lib/" ucrt)))
        (setq native-comp-compiler-options '("-O2"))
        (setq native-comp-driver-options
              (list (concat "-B" gcc-dir)
                    (concat "-B" tool-dir)
                    (concat "-B" lib-dir)
                    (concat "-L" gcc-dir)
                    (concat "-L" lib-dir)))))

