$file = "lib/screens/friends_screen.dart"
$content = Get-Content $file -Raw
$content = $content -replace 'double get minExtent => safeTop \+ 88\.0;', 'double get minExtent => safeTop + 104.0;'
$content = $content -replace 'double get maxExtent => safeTop \+ 100\.0;', 'double get maxExtent => safeTop + 116.0;'
$content = $content -replace '(?s)return ClipRect\(\s*child: BackdropFilter\(\s*filter: ui\.ImageFilter\.blur\(sigmaX: 15, sigmaY: 15\),\s*child: Container\(\s*decoration: BoxDecoration\(\s*gradient: LinearGradient\(.*?\),\s*padding: EdgeInsets\.fromLTRB\(16, safeTop \+ 8, 16, ui\.lerpDouble\(12, 6, t\)!\),', 'return Container(
      color: CupertinoColors.transparent,
      padding: EdgeInsets.fromLTRB(16, safeTop + 8, 16, ui.lerpDouble(12, 6, t)!),
      alignment: Alignment.bottomCenter,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.barColor.resolveFrom(context),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),'
Set-Content $file -Value $content

$file = "lib/screens/activity_screen.dart"
$content = Get-Content $file -Raw
$content = $content -replace 'double get minExtent => safeTop \+ 140\.0;', 'double get minExtent => safeTop + 160.0;'
$content = $content -replace 'double get maxExtent => safeTop \+ 140\.0;', 'double get maxExtent => safeTop + 160.0;'
$content = $content -replace '(?s)return ClipRect\(\s*child: BackdropFilter\(\s*filter: ui\.ImageFilter\.blur\(sigmaX: 15, sigmaY: 15\),\s*child: Container\(\s*decoration: BoxDecoration\(\s*gradient: LinearGradient\(.*?\),\s*padding: EdgeInsets\.fromLTRB\(0, safeTop \+ 8, 0, ui\.lerpDouble\(12, 6, t\)!\),', 'return Container(
      color: CupertinoColors.transparent,
      padding: EdgeInsets.fromLTRB(16, safeTop + 8, 16, ui.lerpDouble(12, 6, t)!),
      alignment: Alignment.bottomCenter,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.barColor.resolveFrom(context),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),'
Set-Content $file -Value $content

$file = "lib/screens/account_screen.dart"
$content = Get-Content $file -Raw
$content = $content -replace 'double get maxExtent => safeTop \+ 60\.0;', 'double get maxExtent => safeTop + 80.0;'
$content = $content -replace 'double get minExtent => safeTop \+ 60\.0;', 'double get minExtent => safeTop + 80.0;'
$content = $content -replace '(?s)return ClipRect\(\s*child: BackdropFilter\(\s*filter: ImageFilter\.blur\(sigmaX: 15, sigmaY: 15\),\s*child: Container\(\s*decoration: BoxDecoration\(\s*gradient: LinearGradient\(.*?\),\s*child: Padding\(\s*padding: EdgeInsets\.only\(top: safeTop, left: 16, right: 16\),', 'return Container(
      color: CupertinoColors.transparent,
      padding: EdgeInsets.fromLTRB(16, safeTop + 8, 16, 8),
      alignment: Alignment.bottomCenter,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.barColor.resolveFrom(context),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),'
Set-Content $file -Value $content
