$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$verifier = Join-Path $repoRoot "project/tools/verify-static.ps1"
$currentIndex = Join-Path $repoRoot "index.html"

function Invoke-Case([string]$Name, [string]$IndexPath, [int]$ExpectedExitCode) {
    & pwsh -NoProfile -File $verifier -RootPath $repoRoot -IndexPath $IndexPath
    $actual = $LASTEXITCODE
    if ($actual -ne $ExpectedExitCode) {
        throw "${Name}: expected exit $ExpectedExitCode, got $actual"
    }
    Write-Host "[weather-static-test] PASS $Name"
}

Invoke-Case -Name "current accepted index" -IndexPath $currentIndex -ExpectedExitCode 0

$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("weather-widget-static-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tempDir | Out-Null
try {
    $current = Get-Content -Raw -Encoding UTF8 -LiteralPath $currentIndex

    $missingEmbed = Join-Path $tempDir "missing-embed.html"
    $current.Replace("weatherwidget-io", "weatherwidget-removed") |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $missingEmbed
    Invoke-Case -Name "missing embed fails" -IndexPath $missingEmbed -ExpectedExitCode 1

    $nonAnchor = Join-Path $tempDir "weather-class-and-target-on-div.html"
    $nonAnchorMarkup = $current.Replace('<a class="weatherwidget-io"', '<div class="weatherwidget-io"').Replace('href="https://forecast7.com/ja/35d69139d69/tokyo/"', 'data-forecast="https://forecast7.com/ja/35d69139d69/tokyo/"').Replace('</a>', '</div>')
    if ($nonAnchorMarkup -ceq $current -or $nonAnchorMarkup -match '(?is)<a\b') {
        throw "non-anchor fixture did not replace the active anchor"
    }
    [System.IO.File]::WriteAllText($nonAnchor, $nonAnchorMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "class and target on a non-anchor cannot satisfy the embed contract" -IndexPath $nonAnchor -ExpectedExitCode 1

    # Reuse the actual page and change only the weather anchor.
    $anchorCases = @(
        @{ Name = 'split anchors'; Markup = '<a class="weatherwidget-io" href="wrong">x</a><a href="https://forecast7.com/ja/35d69139d69/tokyo/">y</a>'; Exit = 1 },
        @{ Name = 'class-like attribute'; Markup = '<a data-class="weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/">x</a>'; Exit = 1 },
        @{ Name = 'raw script anchor text'; Markup = '<script>const x = ''<a class="weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/">x</a>'';</script>'; Exit = 1 },
        @{ Name = 'anchor text in attribute'; Markup = '<div title=''<a class="weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/">x</a>''>x</div>'; Exit = 1 },
        @{ Name = 'class token suffix'; Markup = '<a class="weatherwidget-io-extra" href="https://forecast7.com/ja/35d69139d69/tokyo/">x</a>'; Exit = 1 },
        @{ Name = 'duplicate first class wins'; Markup = '<a class="wrong" class="weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/">x</a>'; Exit = 1 },
        @{ Name = 'duplicate first href wins'; Markup = '<a class="weatherwidget-io" href="wrong" href="https://forecast7.com/ja/35d69139d69/tokyo/">x</a>'; Exit = 1 },
        @{ Name = 'href exact value'; Markup = '<a class="weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/wrong">x</a>'; Exit = 1 },
        @{ Name = 'case-sensitive class value'; Markup = '<a class="Weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/">x</a>'; Exit = 1 },
        @{ Name = 'uppercase attribute names and unquoted values'; Markup = '<A HREF=https://forecast7.com/ja/35d69139d69/tokyo/ CLASS=weatherwidget-io>x</A>'; Exit = 0 },
        @{ Name = 'single quoted class tokens'; Markup = '<a href=''https://forecast7.com/ja/35d69139d69/tokyo/'' class=''one weatherwidget-io two''>x</a>'; Exit = 0 },
        @{ Name = 'first valid duplicate wins'; Markup = '<a class="weatherwidget-io" class="wrong" href="https://forecast7.com/ja/35d69139d69/tokyo/" href="wrong">x</a>'; Exit = 0 }
    )
    foreach ($case in $anchorCases) {
        $casePath = Join-Path $tempDir ('anchor-case-' + [guid]::NewGuid().ToString('N') + '.html')
        $caseMarkup = [regex]::Replace($current, '(?is)<a\b.*?</a>', $case.Markup)
        if ($caseMarkup -ceq $current) { throw 'anchor case did not replace original markup' }
        [System.IO.File]::WriteAllText($casePath, $caseMarkup, [System.Text.UTF8Encoding]::new($false))
        Invoke-Case -Name $case.Name -IndexPath $casePath -ExpectedExitCode $case.Exit
    }

    $manifestActivated = Join-Path $tempDir "manifest-activated.html"
    $manifestReplacement = '  <link rel="manifest" href="manifest.webmanifest" />' + [Environment]::NewLine + '</head>'
    ($current -replace '</head>', $manifestReplacement) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $manifestActivated
    Invoke-Case -Name "duplicate manifest fails" -IndexPath $manifestActivated -ExpectedExitCode 1

    $missingManifest = Join-Path $tempDir "missing-manifest.html"
    $current.Replace('<link rel="manifest" href="./manifest.webmanifest">', '') |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $missingManifest
    Invoke-Case -Name "missing approved manifest fails" -IndexPath $missingManifest -ExpectedExitCode 1

    $wrongManifest = Join-Path $tempDir "wrong-manifest.html"
    $current.Replace('href="./manifest.webmanifest"', 'href="./other.webmanifest"') |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $wrongManifest
    Invoke-Case -Name "wrong manifest fails" -IndexPath $wrongManifest -ExpectedExitCode 1

    $missingTouchIcon = Join-Path $tempDir "missing-touch-icon.html"
    $current.Replace('<link rel="apple-touch-icon" sizes="180x180" href="./apple-touch-icon.png">', '') |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $missingTouchIcon
    Invoke-Case -Name "missing home-screen icon fails" -IndexPath $missingTouchIcon -ExpectedExitCode 1

    $serviceWorkerActivated = Join-Path $tempDir "service-worker-activated.html"
    $serviceWorkerReplacement = '  <script>navigator.serviceWorker.register("./service-worker.js");</script>' + [Environment]::NewLine + '</body>'
    ($current -replace '</body>', $serviceWorkerReplacement) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $serviceWorkerActivated
    Invoke-Case -Name "service-worker activation fails" -IndexPath $serviceWorkerActivated -ExpectedExitCode 1

    $commentedAnchor = Join-Path $tempDir "commented-anchor.html"
    [regex]::Replace($current, '(?is)(<a\b.*?</a>)', '<!--$1-->') |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $commentedAnchor
    Invoke-Case -Name "commented anchor and forecast target fail" -IndexPath $commentedAnchor -ExpectedExitCode 1

    $commentedLoader = Join-Path $tempDir "commented-loader.html"
    [regex]::Replace($current, '(?is)(<script\b[^>]*>.*?weatherwidget\.io/js/widget\.min\.js.*?</script>)', '<!--$1-->') |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $commentedLoader
    Invoke-Case -Name "commented loader fails" -IndexPath $commentedLoader -ExpectedExitCode 1

    $commentedStylesheet = Join-Path $tempDir "commented-stylesheet.html"
    $current.Replace('<link rel="stylesheet" href="style.css" />', '<!-- <link rel="stylesheet" href="style.css" /> -->') |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $commentedStylesheet
    Invoke-Case -Name "commented stylesheet fails" -IndexPath $commentedStylesheet -ExpectedExitCode 1

    $commentBoundaryStylesheet = Join-Path $tempDir "comment-boundary-synthesized-stylesheet.html"
    $commentBoundaryStylesheetMarkup = $current.Replace('<link rel="stylesheet" href="style.css" />', '<<!-- stylesheet removed -->link rel="stylesheet" href="style.css" />')
    [System.IO.File]::WriteAllText($commentBoundaryStylesheet, $commentBoundaryStylesheetMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "comment removal cannot synthesize a stylesheet link" -IndexPath $commentBoundaryStylesheet -ExpectedExitCode 1

    $bogusCommentBoundaryStylesheet = Join-Path $tempDir "bogus-comment-boundary-synthesized-stylesheet.html"
    $bogusCommentBoundaryStylesheetMarkup = $current.Replace('<link rel="stylesheet" href="style.css" />', '<<!bogus>link rel="stylesheet" href="style.css" />')
    [System.IO.File]::WriteAllText($bogusCommentBoundaryStylesheet, $bogusCommentBoundaryStylesheetMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "bogus comment removal cannot synthesize a stylesheet link" -IndexPath $bogusCommentBoundaryStylesheet -ExpectedExitCode 1

    $unrelatedComment = Join-Path $tempDir "unrelated-comment.html"
    $current.Replace('</body>', '<!-- unrelated note --></body>') |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $unrelatedComment
    Invoke-Case -Name "unrelated comment preserves active markup" -IndexPath $unrelatedComment -ExpectedExitCode 0

    $unterminatedBeforeMarkup = Join-Path $tempDir "unterminated-before-markup.html"
    ('<!--' + $current) | Set-Content -Encoding UTF8 -NoNewline -LiteralPath $unterminatedBeforeMarkup
    Invoke-Case -Name "unterminated comment before markup fails closed" -IndexPath $unterminatedBeforeMarkup -ExpectedExitCode 1

    $unterminatedAfterMarkup = Join-Path $tempDir "unterminated-after-markup.html"
    ($current + '<!--') | Set-Content -Encoding UTF8 -NoNewline -LiteralPath $unterminatedAfterMarkup
    Invoke-Case -Name "unterminated comment after active markup preserves checks" -IndexPath $unterminatedAfterMarkup -ExpectedExitCode 0

    $commentedPwa = Join-Path $tempDir "commented-pwa.html"
    $commentedPwaMarkup = '<!-- <link rel="manifest" href="manifest.webmanifest" /><script>navigator.serviceWorker.register("./service-worker.js");</script> -->' + [Environment]::NewLine + '</body>'
    $current.Replace('</body>', $commentedPwaMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $commentedPwa
    Invoke-Case -Name "commented PWA markup does not trigger activation checks" -IndexPath $commentedPwa -ExpectedExitCode 0

    $emptyCommentManifest = Join-Path $tempDir "empty-comment-active-manifest.html"
    $emptyCommentManifestMarkup = '<!--><link rel="manifest" href="manifest.webmanifest" /><!-- separator --></body>'
    $current.Replace('</body>', $emptyCommentManifestMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $emptyCommentManifest
    Invoke-Case -Name "empty comment before active manifest does not hide activation" -IndexPath $emptyCommentManifest -ExpectedExitCode 1

    $emptyCommentServiceWorker = Join-Path $tempDir "empty-comment-active-service-worker.html"
    $emptyCommentServiceWorkerMarkup = '<!---><script>navigator.serviceWorker.register("./service-worker.js");</script><!-- separator --></body>'
    $current.Replace('</body>', $emptyCommentServiceWorkerMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $emptyCommentServiceWorker
    Invoke-Case -Name "empty hyphen comment before active service worker does not hide activation" -IndexPath $emptyCommentServiceWorker -ExpectedExitCode 1

    $bangClosedActiveManifest = Join-Path $tempDir "bang-closed-active-manifest.html"
    $bangClosedManifestMarkup = '<!-- note --!><link rel="manifest" href="manifest.webmanifest" /><!-- separator --></body>'
    $current.Replace('</body>', $bangClosedManifestMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $bangClosedActiveManifest
    Invoke-Case -Name "bang-closed comment does not hide active manifest" -IndexPath $bangClosedActiveManifest -ExpectedExitCode 1

    $scriptCommentMarker = Join-Path $tempDir "script-comment-marker-active-service-worker.html"
    $scriptCommentMarkup = '<script>var marker = "<!--"; navigator.serviceWorker.register("./service-worker.js");</script><!-- separator --></body>'
    $current.Replace('</body>', $scriptCommentMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $scriptCommentMarker
    Invoke-Case -Name "script comment marker does not hide active service worker" -IndexPath $scriptCommentMarker -ExpectedExitCode 1

    $styleCommentMarker = Join-Path $tempDir "style-comment-marker-active-manifest.html"
    $styleCommentMarkup = '<style>.marker::after { content: "<!--"; }</style><link rel="manifest" href="manifest.webmanifest" /><!-- separator --></body>'
    $current.Replace('</body>', $styleCommentMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $styleCommentMarker
    Invoke-Case -Name "style comment marker does not hide active manifest" -IndexPath $styleCommentMarker -ExpectedExitCode 1

    $textareaCommentMarker = Join-Path $tempDir "textarea-comment-marker-active-manifest.html"
    $textareaCommentMarkup = '<textarea><!--</textarea><link rel="manifest" href="manifest.webmanifest" /><!-- separator --></body>'
    $current.Replace('</body>', $textareaCommentMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $textareaCommentMarker
    Invoke-Case -Name "textarea comment marker does not hide active manifest" -IndexPath $textareaCommentMarker -ExpectedExitCode 1

    $titleCommentMarker = Join-Path $tempDir "title-comment-marker-active-service-worker.html"
    $titleCommentMarkup = '<title><!--</title><script>navigator.serviceWorker.register("./service-worker.js");</script><!-- separator --></body>'
    $current.Replace('</body>', $titleCommentMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $titleCommentMarker
    Invoke-Case -Name "title comment marker does not hide active service worker" -IndexPath $titleCommentMarker -ExpectedExitCode 1

    $attributeCommentMarker = Join-Path $tempDir "attribute-comment-marker-active-service-worker.html"
    $attributeCommentMarkup = '<div data-note="<!--"></div><script>navigator.serviceWorker.register("./service-worker.js");</script><!-- separator --></body>'
    $current.Replace('</body>', $attributeCommentMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $attributeCommentMarker
    Invoke-Case -Name "attribute comment marker does not hide active service worker" -IndexPath $attributeCommentMarker -ExpectedExitCode 1

    $scriptDoubleEscapeActiveManifest = Join-Path $tempDir "script-double-escape-active-manifest.html"
    $scriptDoubleEscapeMarkup = '<script><!--<script></script><!-- </script><link rel="manifest" href="manifest.webmanifest"> --></script>' + [Environment]::NewLine + '</body>'
    $current.Replace('</body>', $scriptDoubleEscapeMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $scriptDoubleEscapeActiveManifest
    Invoke-Case -Name "script double-escape state does not hide active manifest" -IndexPath $scriptDoubleEscapeActiveManifest -ExpectedExitCode 1

    $malformedEndTagActiveManifest = Join-Path $tempDir "malformed-end-tag-active-manifest.html"
    $malformedEndTagMarkup = '</ <link rel="manifest" href="manifest.webmanifest" />' + [Environment]::NewLine + '</body>'
    $current.Replace('</body>', $malformedEndTagMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $malformedEndTagActiveManifest
    Invoke-Case -Name "malformed end-tag comment does not add a second manifest" -IndexPath $malformedEndTagActiveManifest -ExpectedExitCode 0

    $cdataHiddenManifest = Join-Path $tempDir "cdata-hidden-active-manifest.html"
    $cdataHiddenManifestMarkup = '<svg><![CDATA[ > <!-- ]]></svg><link rel="manifest" href="manifest.webmanifest"><!-- separator --></body>' + [Environment]::NewLine
    $current.Replace('</body>', $cdataHiddenManifestMarkup) |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $cdataHiddenManifest
    Invoke-Case -Name "CDATA content cannot hide active manifest" -IndexPath $cdataHiddenManifest -ExpectedExitCode 1

    $bogusDeclarationComment = Join-Path $tempDir "bogus-declaration-commented-contract.html"
    $bogusDeclarationCommentMarkup = '<!bogus "><!-- <a class="weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/">Tokyo</a><script src="https://weatherwidget.io/js/widget.min.js"></script><link rel="stylesheet" href="style.css" /><!-- separator -->'
    [System.IO.File]::WriteAllText($bogusDeclarationComment, $bogusDeclarationCommentMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "bogus declaration cannot expose commented contract markup" -IndexPath $bogusDeclarationComment -ExpectedExitCode 1

    $malformedEndTagAnchor = Join-Path $tempDir "malformed-end-tag-commented-anchor.html"
    [regex]::Replace($current, '(?is)(<a\b.*?</a>)', '</ $1') |
        Set-Content -Encoding UTF8 -NoNewline -LiteralPath $malformedEndTagAnchor
    Invoke-Case -Name "malformed end-tag open cannot expose commented anchor" -IndexPath $malformedEndTagAnchor -ExpectedExitCode 1

    $malformedEndTagComment = Join-Path $tempDir "malformed-end-tag-commented-contract.html"
    $malformedEndTagCommentMarkup = '</<!-- > <a class="weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/">Tokyo</a><script src="https://weatherwidget.io/js/widget.min.js"></script><link rel="stylesheet" href="style.css" /><!-- separator -->'
    # Keep the malformed end-tag case unchanged; supply the now-required static icon metadata.
    $approvedIconMetadata = '<link rel="manifest" href="./manifest.webmanifest"><link rel="apple-touch-icon" sizes="180x180" href="./apple-touch-icon.png">'
    [System.IO.File]::WriteAllText($malformedEndTagComment, $approvedIconMetadata + $malformedEndTagCommentMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "malformed end-tag bogus comment ends at first greater-than" -IndexPath $malformedEndTagComment -ExpectedExitCode 0

    $nonAsciiEndTagComment = Join-Path $tempDir "non-ascii-end-tag-commented-contract.html"
    $nonAsciiEndTagCommentMarkup = '</é <a class=''weatherwidget-io'' href=''https://forecast7.com/ja/35d69139d69/tokyo/'' <script src=''https://weatherwidget.io/js/widget.min.js'' <link rel=''stylesheet'' href=''style.css''>'
    [System.IO.File]::WriteAllText($nonAsciiEndTagComment, $nonAsciiEndTagCommentMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "non-ASCII end-tag opener cannot expose contract text" -IndexPath $nonAsciiEndTagComment -ExpectedExitCode 1

    $quotedDoctypeSystemId = Join-Path $tempDir "quoted-doctype-system-id-commented-contract.html"
    $quotedDoctypeSystemIdMarkup = '<!DOCTYPE html SYSTEM "id> <a class=''weatherwidget-io'' href=''https://forecast7.com/ja/35d69139d69/tokyo/''>Tokyo</a><script src=''https://weatherwidget.io/js/widget.min.js''></script><link rel=''stylesheet'' href=''style.css'' />">'
    [System.IO.File]::WriteAllText($quotedDoctypeSystemId, $quotedDoctypeSystemIdMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "quoted doctype identifier cannot expose contract markup" -IndexPath $quotedDoctypeSystemId -ExpectedExitCode 1

    $malformedDoctypeComment = Join-Path $tempDir "malformed-doctype-commented-contract.html"
    $malformedDoctypeCommentMarkup = '<!DOCTYPE "><!-- <a class="weatherwidget-io" href="https://forecast7.com/ja/35d69139d69/tokyo/">Tokyo</a><script src="https://weatherwidget.io/js/widget.min.js"></script><link rel="stylesheet" href="style.css" /><!-- separator -->'
    [System.IO.File]::WriteAllText($malformedDoctypeComment, $malformedDoctypeCommentMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "malformed doctype cannot expose commented contract markup" -IndexPath $malformedDoctypeComment -ExpectedExitCode 1

    $unquotedAttributeQuote = Join-Path $tempDir "unquoted-attribute-quote-commented-contract.html"
    $unquotedAttributeQuoteMarkup = '<div x=foo" ><!-- <a class=''weatherwidget-io'' href=''https://forecast7.com/ja/35d69139d69/tokyo/''>Tokyo</a><script src=''https://weatherwidget.io/js/widget.min.js''></script><link rel=''stylesheet'' href=''style.css'' /> -->'
    [System.IO.File]::WriteAllText($unquotedAttributeQuote, $unquotedAttributeQuoteMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "quote in unquoted attribute cannot expose commented contract markup" -IndexPath $unquotedAttributeQuote -ExpectedExitCode 1

    $selfClosingStartManifest = Join-Path $tempDir "self-closing-start-active-manifest.html"
    $selfClosingStartManifestMarkup = '<div /b="x> <!-- "><link rel="manifest" href="manifest.webmanifest"> -->'
    $selfClosingStartManifestPage = $current.Replace('</body>', $selfClosingStartManifestMarkup + [Environment]::NewLine + '</body>')
    [System.IO.File]::WriteAllText($selfClosingStartManifest, $selfClosingStartManifestPage, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "self-closing start state reconsumes an active manifest" -IndexPath $selfClosingStartManifest -ExpectedExitCode 1

    $slashAttributeName = Join-Path $tempDir "slash-after-attribute-name-commented-contract.html"
    $slashAttributeNameMarkup = '<div a/ = ">  <!-- <a class=''weatherwidget-io'' href=''https://forecast7.com/ja/35d69139d69/tokyo/''>Tokyo</a><script src=''https://weatherwidget.io/js/widget.min.js''></script><link rel=''stylesheet'' href=''style.css'' /> --> ">'
    [System.IO.File]::WriteAllText($slashAttributeName, $slashAttributeNameMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "slash after attribute name cannot expose commented contract markup" -IndexPath $slashAttributeName -ExpectedExitCode 1

    $nbsp = [char]0x00A0
    $nbspUnquotedValue = Join-Path $tempDir "unicode-space-unquoted-attribute-value-commented-contract.html"
    $nbspUnquotedValueMarkup = '<div x=' + $nbsp + '" ><!-- <a class=''weatherwidget-io'' href=''https://forecast7.com/ja/35d69139d69/tokyo/''>Tokyo</a><script src=''https://weatherwidget.io/js/widget.min.js''></script><link rel=''stylesheet'' href=''style.css'' /> -->'
    [System.IO.File]::WriteAllText($nbspUnquotedValue, $nbspUnquotedValueMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "Unicode space stays in an unquoted attribute value" -IndexPath $nbspUnquotedValue -ExpectedExitCode 1

    $unicodeWhitespaceRawText = Join-Path $tempDir "unicode-space-before-textarea-end.html"
    $unicodeWhitespaceRawTextMarkup = '<textarea' + $nbsp + '><!-- <a class=''weatherwidget-io'' href=''https://forecast7.com/ja/35d69139d69/tokyo/''>Tokyo</a><script src=''https://weatherwidget.io/js/widget.min.js''></script><link rel=''stylesheet'' href=''style.css'' /> --></textarea' + $nbsp + '>'
    [System.IO.File]::WriteAllText($unicodeWhitespaceRawText, $unicodeWhitespaceRawTextMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "Unicode space does not start a textarea tag name" -IndexPath $unicodeWhitespaceRawText -ExpectedExitCode 1

    $malformedEndTagActiveManifest = Join-Path $tempDir "malformed-end-tag-open-active-manifest.html"
    $malformedEndTagActiveManifestMarkup = '</<!-- > <link rel="manifest" href="manifest.webmanifest"> -->'
    $malformedEndTagActiveManifestPage = $current.Replace('</body>', $malformedEndTagActiveManifestMarkup + [Environment]::NewLine + '</body>')
    [System.IO.File]::WriteAllText($malformedEndTagActiveManifest, $malformedEndTagActiveManifestPage, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "malformed end-tag bogus comment does not hide active manifest" -IndexPath $malformedEndTagActiveManifest -ExpectedExitCode 1

    $incompleteContractTag = Join-Path $tempDir "incomplete-tag-commented-contract.html"
    $incompleteContractMarkup = '<div x="<a class=''weatherwidget-io'' href=''https://forecast7.com/ja/35d69139d69/tokyo/''>Tokyo</a><script src=''https://weatherwidget.io/js/widget.min.js''></script><link rel=''stylesheet'' href=''style.css'' />'
    [System.IO.File]::WriteAllText($incompleteContractTag, $incompleteContractMarkup, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "incomplete tag cannot satisfy active contract assertions" -IndexPath $incompleteContractTag -ExpectedExitCode 1

    $crlf = Join-Path $tempDir "crlf.html"
    $crlfContent = $current.Replace("`n", "`r`n")
    [System.IO.File]::WriteAllText($crlf, $crlfContent, [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "CRLF input preserves active markup" -IndexPath $crlf -ExpectedExitCode 0

    $empty = Join-Path $tempDir "empty.html"
    [System.IO.File]::WriteAllText($empty, "", [System.Text.UTF8Encoding]::new($false))
    Invoke-Case -Name "empty input fails required markup checks" -IndexPath $empty -ExpectedExitCode 1
}
finally {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
}
