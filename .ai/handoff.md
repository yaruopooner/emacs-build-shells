# AI作業引き継ぎ

最終更新：2026年12月11日（日本時間）

- install-msys2.ps1 と build-all.ps1 に -Help を追加。Windows PowerShell で存在しない設定ファイルと未作成の作業先を渡し、両入口ともヘルプを表示して終了コード 0、作業先未作成を確認。

- 全フェーズの PowerShell 入口で解決済み作業ルートをビルドへ渡し、PowerShell の展開先検査と Bash の先頭ゼロ付き再起動上限を修正。空白入りパスと CLI 上書きで設定確認および代替ビルド子の引数が両入口で一致した。フルビルドは未実施。

- README に `config/msys2-packages.conf` の2配列と `config/emacs-build.conf` の設定項目を表で追加。既定の Emacs ソース取得方法を現行設定の Git タグに合わせ、Org から Markdown を再生成した。

- README の「全フェーズの実行」配下に bootstrap とビルドを移動し、独立した初期設定節へ既定のネイティブコンパイルと `early-init.el` の設定例を記載。Org から Markdown を再生成した。

- README は一括実行を先に紹介し、続けて MSYS2 bootstrap と Emacs ビルドの個別手順を説明する構成へ変更した。Org 正本から Markdown を再生成済み。

- README の本文を句点ごとに改行し、Org から Markdown を再生成した。

- ユーザー環境では -j1、-j2、-j4 の試行で Lisp コンパイルエラーは再現せず。-j1 での再試行手順を README に追記。

- Bash・PowerShell の bootstrap と Emacs ビルドは、ログ生成後の終了時に各処理の所要秒数をログ末尾へ記録する。

- 03:18 のアーカイブ版 AOT ビルドで preloaded 138件を確認。ob-comint.elc の rename 失敗が Emacs 31.1 の Lisp Makefile のループで隠れたため、各子 make の失敗を返すパッチを追加。

- 12月7日のアーカイブ版は AOT=yes でも preloaded が1件だった。アーカイブかつ AOT の場合に、展開済み .elc の時刻を古くして make の再コンパイル対象にする。修正後のフルビルド件数は未確認。

- config/emacs-build.conf で --with-native-compilation=aot を追加。アーカイブ・Git 両方式に適用。

- 配布用 tar.gz は GNU tar の --hard-dereference を使用し、各ハードリンク名に実データを格納する。

- build-all.sh は bootstrap が解決した作業ルートを MSYS2 パスに変換し、build-emacs.sh の --work-root 引数で渡す。単独実行も同じ引数を使用可能。Git 版の成果物名は取得済み configure.ac の GNU Emacs バージョンから決定する。

- `dynamic-library-alist.txt` は生成時に行末の CR を除去し、LF で保存する。

- 全フェーズの入口 build-all.sh / build-all.ps1 を追加。bootstrap 成功時に確定したインストール先を受け取り、UCRT64 ログインシェルで Emacs をビルドする。両入口は代替スクリプトで成功・bootstrap 失敗・ビルド失敗の終了コードを確認。実環境での全フェーズ通し実行は未検証。利用方法は readme.org を参照。

- 未使用の `build-shells/start.options` もユーザー指示で削除し、READMEの削除案内を更新。旧設定の存在検知・移行案内用の参照は維持する。

- 旧MSYS2取得設定サンプル `install-msys2.ps1.options.sample`・`install-msys2.sh.options.sample` をユーザー指示で削除。READMEの旧設定移行節へ非対応と削除を明記し、変更履歴へ追記。Org更新日時を更新しEmacsでMarkdownを再生成。今回の変更は未ステージ・未コミット。既存の未追跡 `build-shells/build.log` は変更していない。

- Bash 本体とテストの `mktemp` の生成名に `YYYYMMDD-HHMMSS.XXXXXX` を使用する。

- `build-emacs.sh` は実行ごとに `.work/emacs-logs/build-emacs.*.log` を作り、標準出力と標準エラーを画面とファイルへ同時に出力する。

- Emacs の DLL 収集では、コピー成功ごとにコピー元・コピー先と選定元を標準出力に記録する。gccjit の配布ファイルもコピー成功ごとにコピー元・コピー先を記録する。

- `build-shells/list-gccjit-files.sh` は `gccjit-probe.c` で DLL を生成し、リンク入力・補助プログラム・再帰的な PE import を抽出する。GCC 16.2.0 の UCRT64 で28件を確認。Emacs ビルドは各 run ディレクトリの `gccjit-files.txt` に出力し、その一覧を配布用コピーに使う。Emacs 31.1 で同期の .eln 生成を確認。Cygwin から runemacs.exe を起動したユーザー環境では、native-comp-driver-options を early-init.el に移した後、起動時の非同期コンパイルも全件正常終了したとの報告。

このファイルと `.ai/` 以下はAI運用専用。人間向けの使い方・設計解説・検証記録はREADMEと `docs/` に置く。作業ルールはルートの `AGENTS.md` を参照する。

- `build-shells/gccjit-probe.c` の条件分岐を Allman スタイルに統一し、指定された2つの関数呼び出しを各1行に整形。

## 作業範囲と制約

- このチャットの作業範囲はEmacsのソース取得とビルドの実装。MSYS2 bootstrapは完了済みの前提とする。
- ShellスクリプトはBash専用。PowerShell入口は維持する。
- Bashのホスト制御はPowerShellを経由しない。Windows固有のホスト操作はCygwinアダプターへ分離する。
- コミット前に差分と検証結果をユーザーへ提示する。push、PR、タグ、developへの統合、masterへのマージは行わない。
- 変更・検証の報告は日本語で行う。

## 現在の状態

- `build-emacs.sh --reuse-build [options-file]` は設定・ビルド関数・GCC版・ソース時刻とGit参照先を照合し、保存済みインストールを新しい作業ディレクトリにコピーして後処理を再実行する。旧形式のビルドはキャッシュ対象外。

- Emacs ビルドでは DLL のコピー後、ビルド済み Emacs の `dynamic-library-alist` から DLL 候補名を1行に1件ずつ出力し、作業ディレクトリの `dynamic-library-alist.txt` に保存する。この一覧から UCRT64 に存在する DLL をコピーし、PE インポートを再帰収集する。

- build-emacs.sh は DLL 収集後、インストール先の gccjit/ucrt64/ に UCRT64 の JIT 補助ツール・DLL・リンク入力を収集する。ローカル Git ビルドの配布物を展開し、28 ファイルが前回の試験セットとハッシュ一致、専用パスでの libgccjit による DLL 生成を確認。Emacs のネイティブコンパイル有効化・起動設定は別段階。

- Emacs ビルド設定を `build-shells/build-emacs.options` から `config/emacs-build.conf` へ移行。ビルドスクリプトの既定パスと README を同期し、任意の設定ファイルを第1引数で指定する方法を維持。

- パッケージ設定の移行が済んだ旧ファイル `build-shells/setup-msys2.options` を削除。Bash・PowerShell の移行警告は維持。

- Bashのグローバル変数をスクリプト先頭の宣言エリアにまとめ、初期値の設定後に値が変わらないものは読み取り専用にするルールを AGENTS.md に追加。 既存のBash本体とテストに適用。bootstrapの共有状態は共通ファイルの宣言エリアにまとめ、設定の再読込や再試行で再代入する値は書き換え可能にした。

- 2026年12月2日、bootstrap完了後にUCRT64から明示実行する `build-shells/build-emacs.sh` を実装。署名付きGNUアーカイブ、Gitタグ・ブランチ、任意パッチ、ビルド・インストール、DLL収集とtar.gz生成を実行ごとに分離。Emacs 30.2は現行UCRT64ヘッダーの `_lseek` 宣言との衝突で停止したため、既定をEmacs 31.1へ変更。実機ログは `.work/emacs-build-final.log`、ローカルGitテストは `.work/emacs-build-fixture-final.log`。変更は未コミット。

- 2026年12月2日、ユーザーがbootstrapの作成完了を確認し、このチャットをEmacsのソース取得とビルドの実装専用に指定した。Cygwin版Gitでbootstrapのコミット `8969d34a` と未追跡の `.work.sh/` を確認した。この時点では実装ファイルを変更していない。

- 2026年12月1日、ユーザーの「サブミットして」により、ステージ済み30ファイルを現在の `codex/modernize-msys2-bootstrap` へコミットする。developへの統合・pushは依頼されておらず実施しない。コミット前にPowerShell/Bash構文、Bash共通・ワーカー、PowerShell設定・再起動の既存テストを確認。差分の空白検査はOrgエクスポート由来のMarkdown改行用末尾空白を許容して実施した。コミットの識別子はGit履歴を参照する。

- Org4件の先頭はEmacsモデル行、2行目は更新日時とし、両者の間には空行を入れず、タイムスタンプ直後に空行を1行置く。2026年12月1日のユーザー修正指示に従ってルールとOrg4件を更新し、修正前に対象をアンステージ、修正後に再ステージした。

- 先頭のshebang・Emacsモデル行のprefixブロック直後に空行をちょうど1行置くルールを追加し、本体・テスト・設定サンプルへ適用済み。処理内容と改行形式は維持。

- Emacsモデル行を統一：実行用Bashはshebangを先頭、2行目にshモード・Bash・UTF-8/LF指定。source専用Bash設定は先頭行、PowerShellと設定サンプルは先頭にpowershellモード・UTF-8/CRLF指定。生成物とKEY=VALUEのmsys2.confは変更対象外。全PowerShell構文とBash構文を確認。今回の変更は未ステージ。

- ユーザー指定によりGit操作をCygwin版 `/usr/bin/git` へ統一。Windows版との実行属性判定差で未ステージ28件が発生していたため、提出対象30ファイルをCygwin版Gitで再ステージし、実行属性もCygwin側へ合わせる。今後Windows版Gitで属性を調整しない。

- 30ファイルのステージ追加後、ユーザーが残りの未ステージ差分も追加するよう指示。残りは既存11ファイルの実行属性 `100755 → 100644` のみだったため、その属性差分もステージに含める。未追跡の構築済み `.work.sh/` は除外。これは直前の実行属性維持方針を上書きする提出状態である。

- ユーザーが `docs/` を含む30ファイルのステージ追加を承認。生成物は含めず、既存追跡ファイルの実行属性はHEADの値を維持する。コミット・統合・pushは引き続き未実施。

- Org4文書の先頭行または2行目に `# last updated : YYYY/MM/DD.HH:mm:ss` を配置。今後のOrg変更時に日本時間の更新時刻へ更新するルールを追加。既存readme.orgにある書式を踏襲し、ユーザー側Emacsの自動更新設定自体は変更していない。

- テスト単体実行の引数・前提条件・コマンド例を、人間向けOrg文書 `tests/readme.org` に保存した。Markdown版は作成していない。

- `docs/` の人間向けレポート2件をMarkdownからOrgへ移行し、元のMarkdownは削除。参照リンクもOrgへ更新した。人間向け文書はOrg正本、将来のMarkdownはOrgからの生成物のみとするルールをAGENTS.mdへ追加。Emacs Orgで表を整形し、見出しとソースブロックの内容保持を確認済み。移行前コピーは `.work/docs-org-migration/` に保持。

- 2026年11月29日、ユーザーの `.work.ps` 削除失敗を調査。元環境は変更せず、59,051項目・ReadOnly属性2,828件を確認。単一ファイル、Tcl msgsディレクトリ、全体をACL・属性付きでコピーした試験はいずれもCygwin rmで削除成功。全体コピーの `rm -rf` は終了0・エラーログ0行で、現時点ではPermission deniedを再現できていない。ReadOnly属性だけを原因と断定しない。証跡は `.work/delete-investigation-125d6933a6e74cb5914a3cec314700b5/rm-errors.log`、元 `.work.ps` は保持。再発時は失敗した実パス・ACL・属性・実行ユーザー・使用中プロセスを採取して比較する。

- 関数名には処理を表す動詞を含めるルールをBash・PowerShell共通でAGENTS.mdへ追加。Bashは接頭辞_動詞_対象、PowerShellはVerb-Nounを基本とする。今回の依頼では既存関数の追加リネームは行っていない。

- Bash関数7件を役割が分かる名前へ変更し、本体・テストの参照を更新済み：`bootstrap_read_config`、`bootstrap_resolve_absolute_path`、`bootstrap_read_state`、`bootstrap_verify_hash`、`bootstrap_set_utf8_locale`、`host_resolve_path`、`bootstrap_run_updates`。全Bash構文と共通処理・ワーカーの既存オフラインテストが合格。実機の取得・更新・コア再起動テストは今回実行していない。

- 共有変数の整理時にPowerShell4ファイルの改行がCRLF/LF混在になったため、`.gitattributes` に従いCRLFへ統一した。構文確認済み。不要なバックスラッシュ単独行は確認されていない。

- PowerShellの共有変数ルールを更新：スクリプト変数は `sUpperCamelCase`、グローバル変数は `gUpperCamelCase`。冒頭に初期化一覧を置き、参照はスコープ省略、代入・更新は明示する。入口とPowerShellテスト3本へ適用。公開param名は維持し、共有変数へコピーする。自動変数・設定変数・ローカル変数は維持。
- 上記変更後、全4ファイルのPowerShell構文、設定15ケース・管理外ディレクトリ・SHA不一致・排他制御・再起動制御・UTF-8文字コードの既存テストが合格。文字コードテストは既存 `.work.sh/msys64` を使用し、取得・更新は行っていない。

- PowerShellの引数括弧内側にも1空白を置くルールを追加し、本体とテスト3本のメソッド呼び出し・関数引数宣言・paramへ適用済み。空の引数括弧・属性宣言・括弧を使わない通常の関数呼び出しは維持。全4ファイルの構文と空白以外のトークン列が変更前と一致することを確認済み。

- PowerShellのAllmanスタイル、制御構文の括弧内側に1空白、グローバル・script変数はUpperCamelCase、ローカル変数・関数引数はsnake_caseとする規則を `install-msys2.ps1` と `tests/` のPowerShellテスト3本へ適用済み。自動変数・環境変数・設定キー等は維持。
- 2026年11月28日、適用後の全PowerShell構文確認と、設定15ケース・管理外ディレクトリ・SHA不一致・排他制御・再起動制御・文字コードの既存テストが合格。文字コードテストのみ制限外で既存 `.work.sh/msys64` のBashを起動した。新規取得・完全更新・Emacsビルドは実行していない。
- `install-msys2.ps1` の関数・制御ブロックはAllman化済み。パイプに渡すスクリプトブロックとハッシュテーブルは従来形式を保持。変更前コピーは `.work/style-backups/install-msys2.before-allman.*.ps1`。変更時にPowerShell構文と改行以外のトークン列の一致を確認済み。

- Bashの `while`・`until`・`for` は本文と `done` を複数行にするルールを追加済み。`setup-msys2.sh` のパッケージ配列構築とコマンド確認のループに適用した。

- Bashの `case` のラベル行には処理を書かず、次の行から4スペースでインデントするルールを追加・適用済み。空の分岐の `;;` も改行する。文字列・ヒアドキュメントは保持。

- Bashの `case` で複数パターンを区切る `|` の前後に空白を1つ入れるルールを追加・適用済み。ヒアドキュメントのテスト入力は変更対象外。

- Bashの連想配列・PowerShellのハッシュテーブルは1行1組のキーと値とし、要素を持つ初期化式は複数行にするルールを追加・適用済み。PowerShellのオブジェクト初期化も同様。

- Bashにも条件分岐の複数行ルールを適用した。`then` は条件と同じ行、本文は4スペース、`else`・`fi` は独立行とする。ヒアドキュメントのテスト入力は変更対象外。

- 作業ブランチ：`codex/modernize-msys2-bootstrap`。起点はローカル `develop` の `b2695b0`。
- 2026年11月26日の確認時点で、実装・設定・テスト・文書に未コミットの変更および未追跡ファイルがある。既存の変更を破棄しない。
- PowerShellとCygwin Bashの正常動作はユーザーも確認済み。実機検証の詳細は下記レポートを参照する。今回の文書整理では環境構築テストを再実行していない。
- UTF-8出力、Cygwin用ダウンローダーの選択、SFXの実行権限不足への対応を実装済み。
- Ubuntu等でのネイティブ環境構築は未実装。LinuxはBash入口のヘルプと設定検証まで対応する。
- READMEはOrgを正本として整形済みで、EmacsのOrg Markdownエクスポートで `readme.md` を生成済み。
- `.work/` などは生成物。未追跡の `.work.sh/` も存在する。テスト環境を無断で削除・移動・Git追加しない。

## 実装の参照先

- `install-msys2.sh`：引数解析、ホスト選択、Bash側の入口。
- `build-shells/bootstrap-common.sh`：設定解析、取得、状態・更新制御、全体の進行。
- `build-shells/host/cygwin.sh`：Cygwinと対象MSYS2のパス変換、展開、対象Bash起動。
- `build-shells/setup-msys2.sh`：MSYS2内の初期化、更新、パッケージ導入、検証。両入口で共用。
- `config/msys2.conf`：コードとして実行しないKEY=VALUE設定。
- `config/msys2-packages.conf`：信頼するBash配列によるパッケージ定義。
- `tests/`：設定・失敗系・ワーカー・Cygwin経路などの検証。

## 人間向けの参照資料

- [利用方法・変更履歴の正本](../readme.org)
- [設計・検証レポート](../docs/msys2-bootstrap-validation.org)
- [2026年11月19日の実行テスト結果](../docs/msys2-bootstrap-test-20261119.org)

設計・検証レポートには初期設計と後日の追記が含まれる。冒頭の「BashからPowerShellへ委譲する」説明は旧設計であり、後日のBash入口分離の記録と現行コードを確認する。

ユーザーが最上位仕様として指定した元文書は `C:/Users/Lee-Adama/Downloads/emacs-build-shells_msys2-modernization_spec.md`。リポジトリ内の文書一覧には含まれておらず、別PCでは同じパスに存在するとは限らない。参照できない場合は推測で補わず、不足を明示する。

## 継続時の確認事項

- 最新のユーザー依頼とGit差分を確認し、Emacsのソース取得とビルドの実装を進める。
- Bashコードの解説は会話で提示済みだが、専用の解説文書には保存していない。PowerShell側の解説はまだ行っていない。
- 再起動上限は既定4回だが、現在の設定解析は0～100を許可する。会話でこの相違を説明済み。変更する場合は仕様の「上限4回」との整合を確認する。
- 元仕様書のリポジトリへの収録はまだ行っていない。
- この一覧は作業の自動実行指示ではない。次に行う変更はユーザーの依頼に従う。
