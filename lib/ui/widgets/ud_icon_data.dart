/// 自动提取自方案 D（v4_dribbble）的 unDraw 双色扁平矢量图标 SVG 定义。
/// 画布统一为 32×32，所有颜色变量由 AppIcon / UdIcon 渲染时解析。
const Map<String, String> kUdIconSvgMap = <String, String>{
  'udPlus': r'''
    <rect x="3.5" y="4.5" width="25" height="23.5" rx="8.5" fill="var(--ud-soft)" transform="rotate(-7 16 16)"/>
    <circle cx="26.5" cy="5.8" r="2" fill="var(--ud-ink)"/>
    <path d="M5.5 11.5a2.5 2.5 0 0 1 2.5-2.5h5.2l2.3 2.5H24a2.5 2.5 0 0 1 2.5 2.5v3.5H5.5v-6z" fill="var(--ud-primary-soft)"/>
    <rect x="5.5" y="13" width="21" height="13.5" rx="4" fill="var(--ud-primary)"/>
    <rect x="14.5" y="15.7" width="3" height="8.1" rx="1.5" fill="#fff"/>
    <rect x="11.95" y="18.25" width="8.1" height="3" rx="1.5" fill="#fff"/>''',
  'udImport': r'''
    <circle cx="16" cy="16" r="13.5" fill="var(--ud-soft)"/>
    <rect x="14.3" y="3.4" width="3.4" height="12" rx="1.7" fill="var(--ud-primary)"/>
    <path d="M9.8 11.6 16 17.8l6.2-6.2" stroke="var(--ud-primary)" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M4.8 18h5.4l1.8 2.8h8l1.8-2.8h5.4v4.7a2.8 2.8 0 0 1-2.8 2.8H7.6a2.8 2.8 0 0 1-2.8-2.8V18z" fill="var(--ud-ink)"/>''',
  'udChart': r'''
    <rect x="3" y="3" width="26" height="26" rx="8.5" fill="var(--ud-soft)"/>
    <circle cx="8.2" cy="8.8" r="1.7" fill="var(--ud-primary)"/>
    <rect x="7.2" y="18.5" width="4.6" height="7.5" rx="2.3" fill="var(--ud-ink)"/>
    <rect x="13.7" y="13.5" width="4.6" height="12.5" rx="2.3" fill="var(--ud-primary-soft)"/>
    <rect x="20.2" y="8.5" width="4.6" height="17.5" rx="2.3" fill="var(--ud-primary)"/>''',
  'udSettings': r'''<circle cx="16" cy="16" r="14.6" fill="var(--ud-soft)"/>
      <rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(0 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(45 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(90 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(135 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(180 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(225 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(270 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(315 16 16)" fill="var(--ud-primary)"/><circle cx="16" cy="16" r="9.8" fill="var(--ud-primary)"/>
      <circle cx="16" cy="16" r="4.6" fill="var(--ud-ink)"/>
      <circle cx="16" cy="16" r="2.1" fill="var(--card-bg)"/>''',
  'udRefresh': r'''
    <path d="M6.8 14.2A9.6 9.6 0 0 1 25.2 12" stroke="var(--ud-primary)" stroke-width="3.3" stroke-linecap="round" fill="none"/>
    <path d="M19.8 7.4 25.7 11.9 20.6 16.6" stroke="var(--ud-primary)" stroke-width="3.3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M25.2 18A9.6 9.6 0 0 1 6.8 20.2" stroke="var(--ud-ink)" stroke-width="3.3" stroke-linecap="round" fill="none"/>
    <path d="M12.2 24.6 6.3 20.1 11.4 15.4" stroke="var(--ud-ink)" stroke-width="3.3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'udHome': r'''
    <circle cx="16" cy="17.2" r="13.2" fill="var(--ud-soft)"/>
    <rect x="21" y="6.6" width="3.4" height="5.8" rx="1.4" fill="var(--ud-ink)"/>
    <path d="M7.8 14.2h16.4v10.9a2.8 2.8 0 0 1-2.8 2.8H10.6a2.8 2.8 0 0 1-2.8-2.8V14.2z" fill="var(--ud-primary)"/>
    <path d="M4.6 15.6 15.2 5.9a1.2 1.2 0 0 1 1.6 0l10.6 9.7" stroke="var(--ud-ink)" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M13.1 27.9v-5.6a2.9 2.9 0 0 1 5.8 0v5.6z" fill="#fff"/>''',
  'udMusic': r'''
    <rect x="4" y="4.5" width="24" height="23" rx="8" fill="var(--ud-soft)" transform="rotate(-8 16 16)"/>
    <g transform="rotate(-8 16 16)">
      <path d="M11.8 22.6V10.4M23.8 20.1V7.6" stroke="var(--ud-primary)" stroke-width="3" stroke-linecap="round" fill="none"/>
      <path d="M11.8 10.2 23.8 7.5" stroke="var(--ud-ink)" stroke-width="3.6" stroke-linecap="round"/>
      <ellipse cx="9.4" cy="23.2" rx="4" ry="3.3" fill="var(--ud-primary)"/>
      <ellipse cx="21.4" cy="20.7" rx="4" ry="3.3" fill="var(--ud-primary)"/>
    </g>''',
  'plus':
      r'''<circle class="ud-blob" cx="16" cy="16" r="13.2" fill="var(--ud-soft)"/>
    <rect x="13.7" y="6" width="4.6" height="20" rx="2.3" fill="var(--ud-primary)"/>
    <rect x="6" y="13.7" width="20" height="4.6" rx="2.3" fill="var(--ud-primary)"/>''',
  'chevronDown':
      r'''<path d="M8 12.5 16 20.5 24 12.5" stroke="var(--ud-ink)" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'chevronUp':
      r'''<path d="M8 19.5 16 11.5 24 19.5" stroke="var(--ud-ink)" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'chevronLeft':
      r'''<path d="M19.5 8 12 16l7.5 8" stroke="var(--ud-ink)" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'chevronRight':
      r'''<path d="M12.5 8l7.5 8-7.5 8" stroke="var(--ud-ink)" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'closeX':
      r'''<path d="M9.5 9.5 22.5 22.5M22.5 9.5 9.5 22.5" stroke="var(--ud-ink)" stroke-width="3.4" stroke-linecap="round" fill="none"/>''',
  'check':
      r'''<path d="M7.5 16.5 13.5 22.5 24.5 10.5" stroke="var(--ud-check-fg, var(--ud-primary))" stroke-width="4.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'heart':
      r'''<path d="M16 27.2 6.4 18.1a6.3 6.3 0 0 1 8.9-8.9l.7.7.7-.7a6.3 6.3 0 0 1 8.9 8.9L16 27.2z" fill="var(--h-c, var(--ud-heart-off))"/>
    <ellipse cx="11.2" cy="12.4" rx="1.8" ry="1.2" transform="rotate(-35 11.2 12.4)" fill="#fff" opacity=".85"/>''',
  'clock':
      r'''<circle class="ud-blob" cx="16" cy="16" r="13.5" fill="var(--ud-soft)"/>
    <circle cx="16" cy="16" r="10.8" fill="var(--ud-primary)"/>
    <path d="M16 10.5V16l4 2.5" stroke="#fff" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'smartphone':
      r'''<rect x="8" y="3.5" width="16" height="25" rx="4.5" fill="var(--ud-ink)"/>
    <rect x="10.2" y="6.5" width="11.6" height="17.8" rx="2.2" fill="var(--ud-primary)"/>
    <path d="M14.2 12.8 18.6 15.4l-4.4 2.6z" fill="#fff"/>
    <rect x="13.5" y="25.5" width="5" height="1.6" rx=".8" fill="#fff"/>''',
  'download':
      r'''<circle class="ud-blob" cx="16" cy="16" r="13.5" fill="var(--ud-soft)"/>
    <rect x="14.3" y="3.4" width="3.4" height="12" rx="1.7" fill="var(--ud-primary)"/>
    <path d="M9.8 11.6 16 17.8l6.2-6.2" stroke="var(--ud-primary)" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M4.8 18h5.4l1.8 2.8h8l1.8-2.8h5.4v4.7a2.8 2.8 0 0 1-2.8 2.8H7.6a2.8 2.8 0 0 1-2.8-2.8V18z" fill="var(--ud-ink)"/>''',
  'crown':
      r'''<path d="M5 9.5 10.5 14 16 6l5.5 8L27 9.5l-2.2 13.5H7.2L5 9.5z" fill="var(--ud-primary)" stroke="var(--ud-primary)" stroke-width="1.6" stroke-linejoin="round"/>
    <circle cx="16" cy="17.5" r="2.2" fill="#fff"/>
    <rect x="7.2" y="23.5" width="17.6" height="3" rx="1.5" fill="var(--ud-ink)"/>''',
  'cloud': r'''<circle cx="12" cy="18" r="5.8" fill="var(--ud-primary)"/>
    <circle cx="18.5" cy="14.5" r="6.8" fill="var(--ud-primary)"/>
    <circle cx="22.5" cy="19" r="4.8" fill="var(--ud-primary)"/>
    <rect x="7" y="18" width="20" height="6.5" rx="3.25" fill="var(--ud-primary)"/>''',
  'lock':
      r'''<path d="M11 14v-3a5 5 0 0 1 10 0v3" stroke="var(--ud-primary)" stroke-width="3.2" stroke-linecap="round" fill="none"/>
    <rect x="7.5" y="13" width="17" height="14" rx="4.2" fill="var(--ud-primary)"/>
    <circle cx="16" cy="19" r="2" fill="#fff"/>
    <rect x="15.2" y="19.5" width="1.6" height="3.8" rx=".8" fill="#fff"/>''',
  'search':
      r'''<circle cx="13.8" cy="13.8" r="8.2" fill="var(--ud-soft)" stroke="var(--ud-primary)" stroke-width="3.4"/>
    <path d="M20 20l6.2 6.2" stroke="var(--ud-ink)" stroke-width="4.2" stroke-linecap="round" fill="none"/>''',
  'radio':
      r'''<path d="M9.5 10.5 21 4.5" stroke="var(--ud-ink)" stroke-width="3" stroke-linecap="round" fill="none"/>
    <rect x="3.5" y="10" width="25" height="17.5" rx="5.2" fill="var(--ud-primary)"/>
    <circle cx="11.5" cy="18.8" r="4.3" fill="var(--ud-soft)"/>
    <circle cx="11.5" cy="18.8" r="1.6" fill="var(--ud-ink)"/>
    <rect x="18.8" y="14.8" width="6" height="3" rx="1.5" fill="#fff"/>
    <rect x="18.8" y="20" width="4" height="3" rx="1.5" fill="var(--ud-primary-soft)"/>''',
  'server':
      r'''<rect x="5" y="5" width="22" height="9" rx="3.5" fill="var(--ud-primary)"/>
    <rect x="5" y="18" width="22" height="9" rx="3.5" fill="var(--ud-ink)"/>
    <circle cx="9.5" cy="9.5" r="1.5" fill="#fff"/>
    <circle cx="9.5" cy="22.5" r="1.5" fill="#fff"/>
    <rect x="13.5" y="8.7" width="8.5" height="1.6" rx=".8" fill="var(--ud-primary-soft)"/>
    <rect x="13.5" y="21.7" width="8.5" height="1.6" rx=".8" fill="#fff" opacity=".65"/>''',
  'disc': r'''<circle cx="16" cy="16" r="12.5" fill="var(--ud-ink)"/>
    <circle cx="16" cy="16" r="9.2" stroke="rgba(255,255,255,.25)" stroke-width="1.4" fill="none"/>
    <circle cx="16" cy="16" r="6" fill="var(--ud-primary)"/>
    <circle cx="16" cy="16" r="2" fill="#fff"/>''',
  'captions':
      r'''<rect x="3" y="4.5" width="26" height="19" rx="5" fill="var(--ud-primary)"/>
    <path d="M10 22.5 8 28.5 16.5 23z" fill="var(--ud-primary)"/>
    <rect x="7.8" y="9.8" width="16.4" height="2.8" rx="1.4" fill="#fff"/>
    <rect x="7.8" y="15.2" width="11" height="2.8" rx="1.4" fill="var(--ud-primary-soft)"/>''',
  'palette':
      r'''<path d="M16 4.2C8.6 4.2 3.2 9.4 3.2 16c0 6.6 5.2 11.8 11.6 11.8 1.9 0 3.1-1.1 3.1-2.7 0-1.1-.6-1.8-.6-2.9 0-1.3 1-2.4 2.7-2.4h2.6c3.1 0 4.4-2 4.4-4.7 0-6.4-5.1-10.9-11-10.9z" fill="var(--ud-primary)"/>
    <circle cx="10" cy="12" r="2" fill="#fff"/>
    <circle cx="16.5" cy="9.3" r="2" fill="var(--ud-primary-soft)"/>
    <circle cx="22.2" cy="12.2" r="2" fill="var(--ud-ink)"/>''',
  'hardDrive':
      r'''<path d="M8 6.5h16l3.5 10h-23z" fill="var(--ud-primary-soft)"/>
    <rect x="3.5" y="15.5" width="25" height="10.5" rx="3.5" fill="var(--ud-primary)"/>
    <rect x="7.5" y="19.7" width="9" height="2" rx="1" fill="var(--ud-ink)"/>
    <circle cx="23" cy="20.7" r="1.6" fill="#fff"/>''',
  'headphones':
      r'''<path d="M7 20v-4a9 9 0 0 1 18 0v4" stroke="var(--ud-ink)" stroke-width="3.4" stroke-linecap="round" fill="none"/>
    <rect x="4.2" y="17.5" width="6.8" height="10.5" rx="3.4" fill="var(--ud-primary)"/>
    <rect x="21" y="17.5" width="6.8" height="10.5" rx="3.4" fill="var(--ud-primary)"/>''',
  'power':
      r'''<path d="M9.5 8.5a9.5 9.5 0 1 0 13 0" stroke="var(--ud-ink)" stroke-width="3.4" stroke-linecap="round" fill="none"/>
    <path d="M16 3.8v11.5" stroke="var(--ud-primary)" stroke-width="4.2" stroke-linecap="round" fill="none"/>''',
  'bluetooth':
      r'''<circle class="ud-blob" cx="16" cy="16" r="13.2" fill="var(--ud-soft)"/>
    <path d="M11.2 10.2 21.2 20.2l-5.2 5.2V6.6l5.2 5.2-10 10" stroke="var(--ud-primary)" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'car':
      r'''<path d="M3.5 19l3.2-8A3 3 0 0 1 9.5 9h13a3 3 0 0 1 2.8 2l3.2 8v4.5a2.5 2.5 0 0 1-2.5 2.5H6a2.5 2.5 0 0 1-2.5-2.5V19z" fill="var(--ud-primary)"/>
    <path d="M8.3 12.5h15.4l2.1 5H6.2l2.1-5z" fill="var(--ud-soft)"/>
    <circle cx="9" cy="25.5" r="3.5" fill="var(--ud-ink)"/>
    <circle cx="23" cy="25.5" r="3.5" fill="var(--ud-ink)"/>''',
  'watch':
      r'''<rect x="11" y="2.5" width="10" height="27" rx="3" fill="var(--ud-ink)"/>
    <rect x="7" y="8" width="18" height="16" rx="5" fill="var(--ud-primary)"/>
    <rect x="9.8" y="10.8" width="12.4" height="10.4" rx="3" fill="var(--ud-soft)"/>
    <path d="M12.5 16h7" stroke="var(--ud-primary)" stroke-width="2.2" stroke-linecap="round" fill="none"/>''',
  'activity':
      r'''<rect x="3.5" y="10.5" width="3.6" height="11" rx="1.8" fill="var(--ud-primary-soft)"/>
    <rect x="8.7" y="6" width="3.6" height="20" rx="1.8" fill="var(--ud-primary)"/>
    <rect x="13.9" y="3" width="3.6" height="26" rx="1.8" fill="var(--ud-ink)"/>
    <rect x="19.1" y="8" width="3.6" height="16" rx="1.8" fill="var(--ud-primary)"/>
    <rect x="24.3" y="12" width="3.6" height="8" rx="1.8" fill="var(--ud-primary-soft)"/>''',
  'volume':
      r'''<path d="M5 12.5h4.5L17 6.5a1 1 0 0 1 1.6.8v17.4a1 1 0 0 1-1.6.8l-7.5-6H5a2.5 2.5 0 0 1-2.5-2.5v-3A2.5 2.5 0 0 1 5 12.5z" fill="var(--ud-primary)"/>
    <path d="M22 11.5a6.5 6.5 0 0 1 0 9M25.2 8a11.5 11.5 0 0 1 0 16" stroke="var(--ud-ink)" stroke-width="2.8" stroke-linecap="round" fill="none"/>''',
  'layers':
      r'''<path d="M3.5 19.5 16 26l12.5-6.5" stroke="var(--ud-primary-soft)" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M3.5 13.5 16 7l12.5 6.5L16 20z" fill="var(--ud-primary)" stroke="var(--ud-primary)" stroke-width="2" stroke-linejoin="round"/>
    <path d="M5 24.5 16 30l11-5.5" stroke="var(--ud-ink)" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" fill="none" opacity=".35"/>''',
  'sliders':
      r'''<rect x="4" y="7.3" width="24" height="3.4" rx="1.7" fill="var(--ud-primary-soft)"/>
    <rect x="4" y="14.3" width="24" height="3.4" rx="1.7" fill="var(--ud-primary-soft)"/>
    <rect x="4" y="21.3" width="24" height="3.4" rx="1.7" fill="var(--ud-primary-soft)"/>
    <circle cx="11" cy="9" r="4.2" fill="var(--ud-primary)" stroke="#fff" stroke-width="1.6"/>
    <circle cx="21" cy="16" r="4.2" fill="var(--ud-ink)" stroke="#fff" stroke-width="1.6"/>
    <circle cx="9" cy="23" r="4.2" fill="var(--ud-primary)" stroke="#fff" stroke-width="1.6"/>''',
  'timer':
      r'''<rect x="13.2" y="2.5" width="5.6" height="3.6" rx="1.6" fill="var(--ud-ink)"/>
    <circle cx="16" cy="17.8" r="11.2" fill="var(--ud-primary)"/>
    <circle cx="16" cy="17.8" r="8" fill="var(--ud-soft)"/>
    <path d="M16 13v4.8l3.5 2" stroke="var(--ud-ink)" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'bedtime':
      r'''<g transform="scale(1.3333)"><path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z" fill="var(--ud-primary)"/></g>
    <path d="M25.5 3.5l1 2.3 2.3 1-2.3 1-1 2.3-1-2.3-2.3-1 2.3-1z" fill="var(--ud-ink)"/>''',
  'sparkles':
      r'''<path d="M12.5 3.5 15.3 10.7 22.5 13.5 15.3 16.3 12.5 23.5 9.7 16.3 2.5 13.5 9.7 10.7Z" fill="var(--ud-primary)" stroke="var(--ud-primary)" stroke-width="1.5" stroke-linejoin="round"/>
    <path d="M24 17.5l1.5 3.8 3.8 1.5-3.8 1.5-1.5 3.8-1.5-3.8-3.8-1.5 3.8-1.5z" fill="var(--ud-ink)"/>''',
  'speed':
      r'''<path d="M5.5 21a10.5 10.5 0 1 1 21 0" stroke="var(--ud-primary)" stroke-width="4.2" stroke-linecap="round" fill="none"/>
    <path d="M16 21l6.5-7.5" stroke="var(--ud-ink)" stroke-width="3.4" stroke-linecap="round" fill="none"/>
    <circle cx="16" cy="21" r="3.2" fill="var(--ud-ink)"/>
    <rect x="7" y="25.5" width="18" height="3" rx="1.5" fill="var(--ud-soft)"/>''',
  'queue':
      r'''<rect x="3.5" y="7" width="15" height="3.6" rx="1.8" fill="var(--ud-primary)"/>
    <rect x="3.5" y="14.2" width="15" height="3.6" rx="1.8" fill="var(--ud-primary)"/>
    <rect x="3.5" y="21.4" width="10" height="3.6" rx="1.8" fill="var(--ud-primary-soft)"/>
    <path d="M21.5 14 29 18.5 21.5 23z" fill="var(--ud-ink)" stroke="var(--ud-ink)" stroke-width="2.4" stroke-linejoin="round"/>''',
  'more': r'''<circle cx="7.5" cy="16" r="3.4" fill="var(--ud-ink)"/>
    <circle cx="16" cy="16" r="3.4" fill="var(--ud-primary)"/>
    <circle cx="24.5" cy="16" r="3.4" fill="var(--ud-ink)"/>''',
  'message':
      r'''<rect x="2.5" y="4.5" width="27" height="19" rx="5.5" fill="var(--ud-primary)"/>
    <path d="M9.5 22.5 7.5 28.5 16 23z" fill="var(--ud-primary)"/>
    <circle cx="10" cy="14" r="2.1" fill="#fff"/>
    <circle cx="16" cy="14" r="2.1" fill="#fff"/>
    <circle cx="22" cy="14" r="2.1" fill="#fff"/>''',
  'info': r'''<circle cx="16" cy="16" r="13" fill="var(--ud-primary)"/>
    <circle cx="16" cy="10.2" r="2" fill="#fff"/>
    <rect x="14.3" y="14" width="3.4" height="9.5" rx="1.7" fill="#fff"/>''',
  'playlistAdd':
      r'''<rect x="3.5" y="7.5" width="14" height="3.4" rx="1.7" fill="var(--ud-ink)"/>
    <rect x="3.5" y="14" width="14" height="3.4" rx="1.7" fill="var(--ud-ink)"/>
    <rect x="3.5" y="20.5" width="9" height="3.4" rx="1.7" fill="var(--ud-primary-soft)"/>
    <circle cx="23.5" cy="21.5" r="7.2" fill="var(--ud-primary)"/>
    <path d="M23.5 18v7M20 21.5h7" stroke="#fff" stroke-width="2.3" stroke-linecap="round" fill="none"/>''',
  'target':
      r'''<circle cx="16" cy="16" r="10.5" fill="var(--ud-soft)" stroke="var(--ud-primary)" stroke-width="3.2"/>
    <circle cx="16" cy="16" r="4.2" fill="var(--ud-ink)"/>''',
  'arrowUp': r'''<circle cx="16" cy="16" r="13.2" fill="var(--ud-primary)"/>
    <path d="M16 22.5V10M10.5 15 16 9.5l5.5 5.5" stroke="#fff" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'key':
      r'''<circle cx="11" cy="11.5" r="5.2" stroke="var(--ud-primary)" stroke-width="3.6" fill="none"/>
    <path d="M15.2 15.7 26 26.5" stroke="var(--ud-ink)" stroke-width="4" stroke-linecap="round" fill="none"/>
    <path d="M21 21l2.8-2.8M23.8 23.8l2.8-2.8" stroke="var(--ud-ink)" stroke-width="3" stroke-linecap="round" fill="none"/>''',
  'logout':
      r'''<path d="M15.5 5.5H10a3.5 3.5 0 0 0-3.5 3.5v14a3.5 3.5 0 0 0 3.5 3.5h5.5" stroke="var(--ud-primary)" stroke-width="3.2" stroke-linecap="round" fill="none"/>
    <path d="M13.5 16H28M22.5 10.5 28 16l-5.5 5.5" stroke="var(--ud-ink)" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'share':
      r'''<path d="M12.8 13.8l7.4-4.8M12.8 18.2l7.4 4.8" stroke="var(--ud-primary-soft)" stroke-width="3" stroke-linecap="round" fill="none"/>
    <circle cx="23.2" cy="7.2" r="4.4" fill="var(--ud-primary)"/>
    <circle cx="8.8" cy="16" r="4.4" fill="var(--ud-ink)"/>
    <circle cx="23.2" cy="24.8" r="4.4" fill="var(--ud-primary)"/>''',
  'languages':
      r'''<rect x="3" y="5" width="26" height="22" rx="6" fill="var(--ud-primary)"/>
    <path d="M8 21.5 11.3 12h2.2L16.8 21.5M9.6 17.8h4.8" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <rect x="19.2" y="11.5" width="5.5" height="2.4" rx="1.2" fill="var(--ud-soft)"/>
    <rect x="19.2" y="17" width="5.5" height="2.4" rx="1.2" fill="var(--ud-primary-soft)"/>''',
  'mic':
      r'''<rect x="11.2" y="3" width="9.6" height="15.5" rx="4.8" fill="var(--ud-primary)"/>
    <path d="M7 14.5a9 9 0 0 0 18 0" stroke="var(--ud-ink)" stroke-width="3" stroke-linecap="round" fill="none"/>
    <path d="M16 23.5v4.5M11 28h10" stroke="var(--ud-ink)" stroke-width="3" stroke-linecap="round" fill="none"/>''',
  'signal':
      r'''<rect x="3.8" y="20" width="4.4" height="7" rx="1.8" fill="var(--ud-ink)"/>
    <rect x="10.2" y="15.5" width="4.4" height="11.5" rx="1.8" fill="var(--ud-ink)"/>
    <rect x="16.6" y="11" width="4.4" height="16" rx="1.8" fill="var(--ud-primary)"/>
    <rect x="23" y="6.5" width="4.4" height="20.5" rx="1.8" fill="var(--ud-primary-soft)"/>''',
  'sort':
      r'''<path d="M10 25V7M5.8 11.2 10 7l4.2 4.2" stroke="var(--ud-primary)" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M22 7v18M17.8 20.8 22 25l4.2-4.2" stroke="var(--ud-ink)" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'repeat':
      r'''<path d="M5 15.5v-3.5a5 5 0 0 1 5-5h14" stroke="var(--ud-primary)" stroke-width="3.2" stroke-linecap="round" fill="none"/>
    <path d="M21 3.5 24.5 7 21 10.5" stroke="var(--ud-primary)" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M27 16.5V20a5 5 0 0 1-5 5H8" stroke="var(--ud-ink)" stroke-width="3.2" stroke-linecap="round" fill="none"/>
    <path d="M11 21.5 7.5 25l3.5 3.5" stroke="var(--ud-ink)" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'repeatOne':
      r'''<path d="M4.5 12.5V10a4 4 0 0 1 4-4h15" stroke="var(--ud-primary)" stroke-width="3" stroke-linecap="round" fill="none"/>
    <path d="M20.5 2.8 23.8 6l-3.3 3.2" stroke="var(--ud-primary)" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M27.5 19.5V22a4 4 0 0 1-4 4h-15" stroke="var(--ud-ink)" stroke-width="3" stroke-linecap="round" fill="none"/>
    <path d="M11.5 23 8.2 26l3.3 3.2" stroke="var(--ud-ink)" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M14 12.8 16.8 10.5v11M13.5 21.5h6.6" stroke="var(--ud-ink)" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'shuffle':
      r'''<path d="M4 9h4.5c5.5 0 8 14 13.5 14h3.8" stroke="var(--ud-primary)" stroke-width="3.1" stroke-linecap="round" fill="none"/>
    <path d="M22.3 19.5 26.5 23l-4.2 3.5" stroke="var(--ud-primary)" stroke-width="3.1" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M4 23h4.5c3.2 0 5.2-4.5 7.3-7.8C17.8 11.8 19.6 9 22 9h3.8" stroke="var(--ud-ink)" stroke-width="3.1" stroke-linecap="round" fill="none"/>
    <path d="M22.3 5.5 26.5 9l-4.2 3.5" stroke="var(--ud-ink)" stroke-width="3.1" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'skipNext':
      r'''<path d="M6.8 8.5 18.8 16 6.8 23.5Z" fill="var(--ud-primary)" stroke="var(--ud-primary)" stroke-width="2.6" stroke-linejoin="round"/>
    <rect x="21" y="7.5" width="4.2" height="17" rx="2.1" fill="var(--ud-ink)"/>''',
  'skipPrev':
      r'''<path d="M25.2 8.5 13.2 16l12 7.5Z" fill="var(--ud-primary)" stroke="var(--ud-primary)" stroke-width="2.6" stroke-linejoin="round"/>
    <rect x="6.8" y="7.5" width="4.2" height="17" rx="2.1" fill="var(--ud-ink)"/>''',
  'play':
      r'''<path d="M10.2 6.8 25.8 16l-15.6 9.2Z" fill="var(--icon-fg, var(--ud-primary))" stroke="var(--icon-fg, var(--ud-primary))" stroke-width="2.6" stroke-linejoin="round"/>''',
  'pause':
      r'''<rect x="9" y="6.8" width="5" height="18.4" rx="2.5" fill="var(--icon-fg, var(--ud-primary))"/>
    <rect x="18" y="6.8" width="5" height="18.4" rx="2.5" fill="var(--icon-fg, var(--ud-primary))"/>''',
  'textMinus':
      r'''<path d="M5 24 10.5 9h3L19 24M7 19h10" stroke="var(--ud-primary)" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M22 16h7" stroke="var(--ud-ink)" stroke-width="3" stroke-linecap="round" fill="none"/>''',
  'textPlus':
      r'''<path d="M4 24 9.5 9h3L18 24M6 19h10" stroke="var(--ud-primary)" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M25 11.5v8M21 15.5h8" stroke="var(--ud-ink)" stroke-width="2.8" stroke-linecap="round" fill="none"/>''',
  'fileText':
      r'''<path d="M8 3h11l6 6v17a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3z" fill="var(--ud-primary)"/>
    <path d="M19 3l6 6h-4.5A1.5 1.5 0 0 1 19 7.5V3z" fill="var(--ud-primary-soft)"/>
    <rect x="9" y="14" width="12" height="2.4" rx="1.2" fill="#fff"/>
    <rect x="9" y="19" width="8" height="2.4" rx="1.2" fill="var(--ud-soft)"/>''',
  'arrowLeft':
      r'''<path d="M26 16H6.5M13 8.5 5.5 16l7.5 7.5" stroke="var(--ud-ink)" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'arrowRight':
      r'''<path d="M6 16h19.5M19 8.5l7.5 7.5-7.5 7.5" stroke="var(--ud-ink)" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'trash':
      r'''<path d="M7 9h18M12 9V5.5h8V9" stroke="var(--ud-ink)" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round" fill="none"/><path d="M9 11.5h14l-1.2 15H10.2L9 11.5z" fill="var(--ud-primary)"/><path d="M13 15v7.5M19 15v7.5" stroke="#fff" stroke-width="2.2" stroke-linecap="round"/>''',
  'folder':
      r'''<path d="M4 8a3 3 0 0 1 3-3h6l3 3h9a3 3 0 0 1 3 3v13a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3V8z" fill="var(--ud-primary)"/><rect x="8" y="15" width="16" height="4" rx="2" fill="var(--ud-soft)"/>''',
  'person':
      r'''<circle cx="16" cy="11" r="6.2" fill="var(--ud-primary)"/><path d="M5 28c0-5.8 4.9-9.5 11-9.5s11 3.7 11 9.5z" fill="var(--ud-ink)"/>''',
  'sun':
      r'''<circle cx="16" cy="16" r="7" fill="var(--ud-primary)"/><path d="M16 3v3M16 26v3M3 16h3M26 16h3M6.8 6.8l2.1 2.1M23.1 23.1l2.1 2.1M25.2 6.8l-2.1 2.1M8.9 23.1l-2.1 2.1" stroke="var(--ud-ink)" stroke-width="2.6" stroke-linecap="round"/>''',
  'moon':
      r'''<path d="M22.5 20.5A10 10 0 0 1 11.5 9.5a10 10 0 1 0 11 11z" fill="var(--ud-primary)"/><circle cx="22" cy="9" r="2.4" fill="var(--ud-ink)"/>''',
  'link':
      r'''<path d="M13.5 18.5a5 5 0 0 1 0-7l4-4a5 5 0 0 1 7 7l-2 2M18.5 13.5a5 5 0 0 1 0 7l-4 4a5 5 0 0 1-7-7l2-2" stroke="var(--ud-primary)" stroke-width="3.2" stroke-linecap="round" fill="none"/>''',
  'wifi':
      r'''<path d="M4 13a18 18 0 0 1 24 0M8.5 18a11 11 0 0 1 15 0" stroke="var(--ud-primary)" stroke-width="3.4" stroke-linecap="round" fill="none"/><circle cx="16" cy="24" r="3" fill="var(--ud-ink)"/>''',
  'alert':
      r'''<path d="M14.3 5.2a2 2 0 0 1 3.4 0l11 19.2A2 2 0 0 1 27 26.5H5a2 2 0 0 1-1.7-3.1l11-19.2z" fill="var(--ud-primary)"/><rect x="14.2" y="11" width="3.6" height="8.5" rx="1.8" fill="#fff"/><circle cx="16" cy="22.8" r="2" fill="#fff"/>''',
  'edit':
      r'''<path d="M7 25h5l15-15a3.5 3.5 0 0 0-5-5L7 20v5z" fill="var(--ud-primary)"/><path d="M18 8.5 23 13" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/>''',

  // UD_ALIAS 别名，保持与 HTML 原型一致
  'settings': r'''<circle cx="16" cy="16" r="14.6" fill="var(--ud-soft)"/>
      <rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(0 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(45 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(90 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(135 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(180 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(225 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(270 16 16)" fill="var(--ud-primary)"/><rect x="13.75" y="2.7" width="4.5" height="6.4" rx="2" transform="rotate(315 16 16)" fill="var(--ud-primary)"/><circle cx="16" cy="16" r="9.8" fill="var(--ud-primary)"/>
      <circle cx="16" cy="16" r="4.6" fill="var(--ud-ink)"/>
      <circle cx="16" cy="16" r="2.1" fill="var(--card-bg)"/>''',
  'barChart': r'''
    <rect x="3" y="3" width="26" height="26" rx="8.5" fill="var(--ud-soft)"/>
    <circle cx="8.2" cy="8.8" r="1.7" fill="var(--ud-primary)"/>
    <rect x="7.2" y="18.5" width="4.6" height="7.5" rx="2.3" fill="var(--ud-ink)"/>
    <rect x="13.7" y="13.5" width="4.6" height="12.5" rx="2.3" fill="var(--ud-primary-soft)"/>
    <rect x="20.2" y="8.5" width="4.6" height="17.5" rx="2.3" fill="var(--ud-primary)"/>''',
  'import': r'''
    <circle cx="16" cy="16" r="13.5" fill="var(--ud-soft)"/>
    <rect x="14.3" y="3.4" width="3.4" height="12" rx="1.7" fill="var(--ud-primary)"/>
    <path d="M9.8 11.6 16 17.8l6.2-6.2" stroke="var(--ud-primary)" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M4.8 18h5.4l1.8 2.8h8l1.8-2.8h5.4v4.7a2.8 2.8 0 0 1-2.8 2.8H7.6a2.8 2.8 0 0 1-2.8-2.8V18z" fill="var(--ud-ink)"/>''',
  'refresh': r'''
    <path d="M6.8 14.2A9.6 9.6 0 0 1 25.2 12" stroke="var(--ud-primary)" stroke-width="3.3" stroke-linecap="round" fill="none"/>
    <path d="M19.8 7.4 25.7 11.9 20.6 16.6" stroke="var(--ud-primary)" stroke-width="3.3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M25.2 18A9.6 9.6 0 0 1 6.8 20.2" stroke="var(--ud-ink)" stroke-width="3.3" stroke-linecap="round" fill="none"/>
    <path d="M12.2 24.6 6.3 20.1 11.4 15.4" stroke="var(--ud-ink)" stroke-width="3.3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
  'home': r'''
    <circle cx="16" cy="17.2" r="13.2" fill="var(--ud-soft)"/>
    <rect x="21" y="6.6" width="3.4" height="5.8" rx="1.4" fill="var(--ud-ink)"/>
    <path d="M7.8 14.2h16.4v10.9a2.8 2.8 0 0 1-2.8 2.8H10.6a2.8 2.8 0 0 1-2.8-2.8V14.2z" fill="var(--ud-primary)"/>
    <path d="M4.6 15.6 15.2 5.9a1.2 1.2 0 0 1 1.6 0l10.6 9.7" stroke="var(--ud-ink)" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
    <path d="M13.1 27.9v-5.6a2.9 2.9 0 0 1 5.8 0v5.6z" fill="#fff"/>''',
  'music': r'''
    <rect x="4" y="4.5" width="24" height="23" rx="8" fill="var(--ud-soft)" transform="rotate(-8 16 16)"/>
    <g transform="rotate(-8 16 16)">
      <path d="M11.8 22.6V10.4M23.8 20.1V7.6" stroke="var(--ud-primary)" stroke-width="3" stroke-linecap="round" fill="none"/>
      <path d="M11.8 10.2 23.8 7.5" stroke="var(--ud-ink)" stroke-width="3.6" stroke-linecap="round"/>
      <ellipse cx="9.4" cy="23.2" rx="4" ry="3.3" fill="var(--ud-primary)"/>
      <ellipse cx="21.4" cy="20.7" rx="4" ry="3.3" fill="var(--ud-primary)"/>
    </g>''',
};
