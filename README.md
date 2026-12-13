# Source Code Merger

PowerShellで動作する、ソースコード収集・結合ツールです。

指定したフォルダやファイルからソースコードを収集し、1つのテキストファイルに結合します。

SHA-256によるファイル変更検出機能を備えており、ソースコードに変更があった場合のみ、新しい統合ファイルを生成します。

コードレビュー、ソースコード解析、AIによるコード調査など、複数ファイルの内容をまとめて確認したい場合に利用できます。

## Features

- **ソースコードの収集・結合**
  - 指定したフォルダを再帰的に検索
  - 指定した個別ファイルの追加
  - 拡張子による収集対象の絞り込み

- **収集対象のカスタマイズ**
  - 対象フォルダの指定
  - 対象ファイルの指定
  - 除外フォルダの指定
  - 除外ファイルの指定

- **変更検出**
  - SHA-256によるファイル内容の比較
  - ファイルの追加・変更・削除を検出
  - 変更があった場合のみ統合ファイルを生成

- **バージョン管理**
  - 番号付きの統合ファイルを自動生成
  - 過去の統合ファイルを保持

- **ディレクトリ情報**
  - 収集対象ファイルの一覧を出力

## Requirements

- Windows
- Windows PowerShell 5.1 以降

追加のPowerShellモジュールは必要ありません。

## Directory Structure

```text
SourceCodeMerger/
├── joint.ps1
├── config.json
├── README.md
├── LICENSE
└── output/
    ├── Source_001.txt
    ├── Source_002.txt
    ├── Source_State.json
    └── Directory_Tree.txt
```

`output` フォルダとその中身は、実行時に自動生成されます。

## Installation

1. リポジトリをClone、またはダウンロードします。
2. `joint.ps1` と `config.json` を同じフォルダに配置します。
3. `config.json` を編集して収集対象を設定します。
4. PowerShellから `joint.ps1` を実行します。

## Usage

PowerShellを開き、ツールの配置フォルダに移動して実行します。

```powershell
.\joint.ps1
```

実行すると、設定ファイルに従ってソースコードの収集・変更検出・統合ファイルの生成が行われます。

### Execution Policy

実行ポリシーによってスクリプトの実行が制限されている場合は、現在のPowerShellセッションに限って以下を実行してください。

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

## Configuration

収集対象や出力方法は `config.json` で設定します。

### Example

```json
{
    "RootDirectory": ".",

    "IncludeDirectories": [
        "src",
        "include",
        "configs"
    ],

    "IncludeFiles": [
        "CMakeLists.txt"
    ],

    "IncludeExtensions": [
        ".c",
        ".h",
        ".cpp",
        ".hpp",
        ".cc",
        ".hh",
        ".cxx",
        ".hxx",
        ".cs",
        ".py",
        ".java",
        ".js",
        ".ts",
        ".json",
        ".xml",
        ".html",
        ".css",
        ".ps1",
        ".cmake",
        ".txt"
    ],

    "ExcludeDirectories": [
        "build",
        "Debug",
        "Release",
        ".git"
    ],

    "ExcludeFiles": [
        "lv_conf_internal.h",
        "temporary.c"
    ],

    "OutputDirectory": "output",

    "GenerateVersionedSource": true,
    "GenerateDirectoryTree": true,

    "VersionPrefix": "Source_",
    "VersionDigits": 3
}
```

### Configuration Parameters

| Parameter | Description |
|---|---|
| `RootDirectory` | 収集対象の基準ディレクトリ |
| `IncludeDirectories` | 収集対象のフォルダ |
| `IncludeFiles` | 個別に収集するファイル |
| `IncludeExtensions` | 収集対象とする拡張子 |
| `ExcludeDirectories` | 除外するフォルダ |
| `ExcludeFiles` | 除外するファイル |
| `OutputDirectory` | 出力先フォルダ |
| `GenerateVersionedSource` | 統合ファイルの生成・変更状態の保存 |
| `GenerateDirectoryTree` | ファイル一覧の生成 |
| `VersionPrefix` | 統合ファイルのファイル名接頭辞 |
| `VersionDigits` | バージョン番号の桁数 |

### RootDirectory

収集対象の基準ディレクトリを指定します。

相対パスの場合は `joint.ps1` の配置フォルダを基準にします。

```json
"RootDirectory": "."
```

### IncludeDirectories

収集対象のフォルダを指定します。

指定したフォルダ以下は再帰的に検索されます。

```json
"IncludeDirectories": [
    "src",
    "include",
    "configs"
]
```

### IncludeFiles

フォルダ指定とは別に、個別のファイルを指定できます。

```json
"IncludeFiles": [
    "CMakeLists.txt",
    "Makefile"
]
```

個別指定したファイルは `IncludeExtensions` の制限を受けません。

ただし、`ExcludeFiles` に指定されたファイルは除外されます。

### IncludeExtensions

収集対象とする拡張子を指定します。

```json
"IncludeExtensions": [
    ".c",
    ".h",
    ".cpp",
    ".hpp"
]
```

空配列にすると、拡張子による制限を行いません。

### ExcludeDirectories

収集対象から除外するフォルダを指定します。

```json
"ExcludeDirectories": [
    "build",
    "Debug",
    "Release",
    ".git"
]
```

フォルダ名だけでなく、相対パスによる指定も可能です。

```json
"ExcludeDirectories": [
    "build",
    "src/generated"
]
```

### ExcludeFiles

収集対象から除外するファイルを指定します。

```json
"ExcludeFiles": [
    "temporary.c",
    "src/internal.h"
]
```

ファイル名または相対パスで指定できます。

### OutputDirectory

生成ファイルの出力先を指定します。

```json
"OutputDirectory": "output"
```

相対パスの場合は `RootDirectory` を基準にします。

出力フォルダは収集対象から自動的に除外されます。

### GenerateVersionedSource

統合ファイルの生成と変更状態の保存を有効・無効にします。

```json
"GenerateVersionedSource": true
```

`true` の場合、初回実行時またはソースコードに変更があった場合に、新しい統合ファイルを生成します。

`false` の場合、統合ファイルの生成と変更状態の保存は行いません。

### GenerateDirectoryTree

ファイル一覧の出力を有効・無効にします。

```json
"GenerateDirectoryTree": true
```

### VersionPrefix / VersionDigits

統合ファイルの名前と番号の桁数を指定します。

```json
"VersionPrefix": "Source_",
"VersionDigits": 3
```

生成例：

```text
Source_001.txt
Source_002.txt
Source_003.txt
```

既存ファイルの最大番号を確認して、次の番号を自動的に割り当てます。

## Output Files

実行後、出力フォルダには以下のファイルが生成されます。

| File | Description |
|---|---|
| `Source_001.txt` | 収集したソースコードの統合ファイル |
| `Source_State.json` | 前回実行時のファイル情報とSHA-256ハッシュ |
| `Directory_Tree.txt` | 収集対象ファイルの一覧 |

### Versioned Source

ソースコードに変更があった場合のみ、新しい統合ファイルが生成されます。

変更がない場合は、新しい統合ファイルを生成しません。

統合ファイルには、ファイルの相対パスとファイル内容が記録されます。

### Change Detection

`Source_State.json` に保存された前回のハッシュ値と、現在のファイルのハッシュ値を比較します。

以下の場合に変更として検出します。

- ファイルが新しく追加された
- ファイルの内容が変更された
- ファイルが削除された

初回実行時は比較対象が存在しないため、収集対象の統合ファイルを生成します。

## Notes

- 対象はテキストファイルです。バイナリファイルの結合には対応していません。
- `IncludeDirectories` に存在しないフォルダを指定した場合は警告を表示して処理を続行します。
- `IncludeFiles` に存在しないファイルを指定した場合も警告を表示して処理を続行します。
- `Directory_Tree.txt` は収集対象ファイルの一覧です。空のフォルダは表示されません。
- `GenerateVersionedSource` を無効にすると、変更状態の保存も行われません。
- 収集対象の設定を変更した場合、対象ファイルの増減も変更として検出されます。

## License

This project is licensed under the MIT License.

See the [LICENSE](LICENSE) file for details.

## Author

Created as a personal tool for source code analysis and development support.
