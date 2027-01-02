import Foundation
import SwiftUI
import UIKit
import WebKit

// MARK: - User-Agent 設定

enum UserAgentMode: String, CaseIterable, Identifiable {
    case standard
    case desktopSafari
    case iPadSafari

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "標準"
        case .desktopSafari: return "Mac Safari"
        case .iPadSafari: return "iPad Safari"
        }
    }

    var userAgent: String? {
        switch self {
        case .standard:
            return nil
        case .desktopSafari:
            return "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Safari/605.1.15"
        case .iPadSafari:
            return "Mozilla/5.0 (iPad; CPU OS 17_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Mobile/15E148 Safari/604.1"
        }
    }
}

// MARK: - WebView 用スクリプト

enum WebScripts {
    static let styleElementID = "svp-focus-css"

    /// Web 教材の DOM 診断に基づく内蔵 CSS（viewer / slide 両対応・本棚には無影響）
    static let builtInFocusCSS = """
    /* 共通: 激重ペンレイヤーを無効化 */
    .likePenViewBox {
        display: none !important;
    }
    .write-info,
    .write-info_write-area,
    .write-info_ui-area {
        pointer-events: none !important;
    }

    /* 紙面ビューア (viewer.html): ツールバーと浮きパネルを隠し、左右の丸矢印は下バーに統一したため透明化（クリック先は生かす） */
    #toolbarArea,
    #navi_panel_body {
        display: none !important;
    }
    html body #BtnBox_LH,
    html body #BtnBox_RH,
    html body #BtnBox_LH *,
    html body #BtnBox_RH * {
        opacity: 0 !important;
        visibility: hidden !important;
        pointer-events: none !important;
    }

    /* 小問スライドビューア (slide viewer): ネイティブ UI に置き換えたボタンだけ透明化（Hammer.js 用に座標は残す） */
    body:has(#BtnBox_LL) #BtnBox_LL,
    body:has(#BtnBox_LL) #BtnBox_LH,
    body:has(#BtnBox_LL) #BtnBox_RH {
        opacity: 0 !important;
        pointer-events: none !important;
    }

    /* コンテンツボタンの丸アイコン/文字だけ消して、子要素のリンク一覧ポップアップ（#popupContentsLinkList）は右上にくっきり表示 */
    body:has(#BtnBox_LL) #BtnBox_LT {
        position: fixed !important;
        top: 6px !important;
        right: 8px !important;
        left: auto !important;
        width: 0 !important;
        height: 0 !important;
        z-index: 999 !important;
        overflow: visible !important;
    }
    body:has(#BtnBox_LL) #contentsUp {
        background: transparent !important;
        border: none !important;
        box-shadow: none !important;
        width: 0 !important;
        height: 0 !important;
        padding: 0 !important;
        margin: 0 !important;
        min-width: 0 !important;
        min-height: 0 !important;
        overflow: visible !important;
        pointer-events: none !important;
    }
    body:has(#BtnBox_LL) #contentsUp > span {
        display: none !important;
    }
    body:has(#BtnBox_LL) #popupContentsLinkList {
        display: none !important;
    }

    /* 上部タイマー帯（#stickyheader）はネイティブ上バーへ引っ越したので隠す */
    body:has(#BtnBox_LL) #stickyheader {
        display: none !important;
    }

    /* グレー背景だけ純白にする（問題画像・拡大縮小 transform・#contentsImgMarginArea は一切触らない！） */
    html:has(#BtnBox_LL),
    body:has(#BtnBox_LL),
    body:has(#BtnBox_LL) #app,
    body:has(#BtnBox_LL) #wrap,
    body:has(#BtnBox_LL) #wrapContents {
        background: #ffffff !important;
        background-color: #ffffff !important;
    }

    /* 学習の記録と Web 版の解答ドロワーは完全廃止（指針/答/詳解はネイティブパネルで表示） */
    body:has(#BtnBox_LL) #ansTabBox {
        display: none !important;
    }
    body:has(#BtnBox_LL) .sideMenuLearningRecord {
        display: none !important;
    }

    /* 本棚ページ最適化（#filter_sub 存在時のみ適用・固有名詞ゼロ） */
    html:has(#filter_sub),
    body:has(#filter_sub) {
        background: #f4f6f9 !important;
        margin: 0 !important;
        padding: 0 !important;
        overflow-x: hidden !important;
    }
    body:has(#filter_sub) #app {
        background: #f4f6f9 !important;
        min-height: 100vh !important;
        width: 100% !important;
        max-width: 100% !important;
        box-sizing: border-box !important;
    }
    body:has(#filter_sub) #header {
        position: sticky !important;
        top: 0 !important;
        z-index: 900 !important;
        width: 100% !important;
        height: auto !important;
        min-height: 60px !important;
        padding: 12px 20px !important;
        box-sizing: border-box !important;
        display: flex !important;
        align-items: center !important;
        flex-wrap: wrap !important;
        gap: 10px !important;
        background: rgba(244, 246, 249, 0.86) !important;
        -webkit-backdrop-filter: blur(22px) saturate(160%) !important;
        backdrop-filter: blur(22px) saturate(160%) !important;
        border-bottom: 0.5px solid rgba(0, 0, 0, 0.08) !important;
    }
    body:has(#filter_sub) #filter_sub {
        position: static !important;
        display: flex !important;
        align-items: center !important;
        gap: 8px !important;
        width: auto !important;
        height: auto !important;
        margin: 0 !important;
        padding: 0 !important;
    }
    body:has(#filter_sub) #filter_sub button.menu_style {
        height: 34px !important;
        min-width: 72px !important;
        padding: 0 16px !important;
        border-radius: 999px !important;
        border: 0.5px solid rgba(0, 0, 0, 0.10) !important;
        background: rgba(255, 255, 255, 0.92) !important;
        color: #1c1e22 !important;
        font-size: 13px !important;
        font-weight: 600 !important;
        box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06) !important;
        margin: 0 !important;
    }
    body:has(#filter_sub) #filter_sub button.menu_style.select {
        background: #0a73e0 !important;
        border-color: #0a73e0 !important;
        color: #ffffff !important;
        box-shadow: 0 2px 8px rgba(10, 115, 224, 0.28) !important;
    }
    body:has(#filter_sub) .mb_add_icon {
        width: 34px !important;
        height: 34px !important;
        border-radius: 999px !important;
        background: rgba(255, 255, 255, 0.92) !important;
        border: 0.5px solid rgba(0, 0, 0, 0.10) !important;
        display: flex !important;
        align-items: center !important;
        justify-content: center !important;
        margin: 0 !important;
        padding: 0 !important;
        box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06) !important;
    }
    body:has(#filter_sub) .mb_add_icon img {
        width: 18px !important;
        height: 18px !important;
    }
    body:has(#filter_sub) #sort_btn {
        position: static !important;
        margin-left: auto !important;
        height: 34px !important;
        padding: 0 14px !important;
        border-radius: 999px !important;
        border: 0.5px solid rgba(0, 0, 0, 0.10) !important;
        background: rgba(255, 255, 255, 0.92) !important;
        color: #1c1e22 !important;
        font-size: 12.5px !important;
        font-weight: 600 !important;
        box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06) !important;
        display: inline-flex !important;
        align-items: center !important;
        gap: 6px !important;
    }
    body:has(#filter_sub) #account_acc {
        position: relative !important;
        top: auto !important;
        right: auto !important;
        left: auto !important;
        width: auto !important;
        max-width: 210px !important;
        height: 34px !important;
        border-radius: 999px !important;
        border: 0.5px solid rgba(0, 0, 0, 0.10) !important;
        background: rgba(255, 255, 255, 0.92) !important;
        box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06) !important;
        overflow: hidden !important;
        display: flex !important;
        align-items: center !important;
        font-size: 12px !important;
    }
    body:has(#filter_sub) #account_acc[style*="display: block"],
    body:has(#filter_sub) #account_acc:focus-within {
        overflow: visible !important;
    }

    body:has(#filter_sub) .mainContents {
        width: 100% !important;
        max-width: 100% !important;
        margin: 0 !important;
        padding: 0 !important;
        height: auto !important;
        background: transparent !important;
        box-sizing: border-box !important;
    }
    body:has(#filter_sub) section#main {
        background: transparent !important;
        padding: 24px 26px 110px 26px !important;
        margin: 0 !important;
        height: auto !important;
        min-height: calc(100vh - 70px) !important;
        box-sizing: border-box !important;
        display: grid !important;
        grid-template-columns: repeat(auto-fill, minmax(168px, 1fr)) !important;
        gap: 28px 22px !important;
        align-items: start !important;
    }
    /* 古い横長グレー棚板をすっきり消す */
    body:has(#filter_sub) section#main::before,
    body:has(#filter_sub) section#main::after,
    body:has(#filter_sub) .book_textbook::before,
    body:has(#filter_sub) .book_textbook::after,
    body:has(#filter_sub) .book_foot::before,
    body:has(#filter_sub) .book_foot::after {
        display: none !important;
        background: none !important;
        box-shadow: none !important;
    }
    body:has(#filter_sub) .book_textbook {
        position: relative !important;
        width: 100% !important;
        height: auto !important;
        margin: 0 !important;
        padding: 14px 12px 12px 12px !important;
        border-radius: 16px !important;
        background: #ffffff !important;
        border: 0.5px solid rgba(0, 0, 0, 0.06) !important;
        box-shadow: 0 4px 14px rgba(0, 0, 0, 0.06) !important;
        box-sizing: border-box !important;
        display: flex !important;
        flex-direction: column !important;
        align-items: center !important;
        transition: transform 0.14s ease, box-shadow 0.14s ease !important;
    }
    body:has(#filter_sub) .book_textbook:active {
        transform: scale(0.97) !important;
        box-shadow: 0 2px 6px rgba(0, 0, 0, 0.08) !important;
    }
    body:has(#filter_sub) .book_textbook > .flex_wrap_row {
        display: flex !important;
        justify-content: center !important;
        align-items: flex-start !important;
        width: 100% !important;
        height: auto !important;
        background: transparent !important;
    }
    body:has(#filter_sub) .book_img {
        width: auto !important;
        max-width: 100% !important;
        height: auto !important;
        margin: 0 !important;
        display: flex !important;
        justify-content: center !important;
    }
    body:has(#filter_sub) .book_img img {
        max-width: 132px !important;
        width: 100% !important;
        height: auto !important;
        border-radius: 8px !important;
        box-shadow: 0 6px 16px rgba(0, 0, 0, 0.14), 2px 0 0 rgba(0, 0, 0, 0.05) !important;
    }
    body:has(#filter_sub) .book_foot {
        width: 100% !important;
        height: auto !important;
        margin-top: 10px !important;
        padding: 0 !important;
        background: transparent !important;
        text-align: center !important;
        display: flex !important;
        justify-content: center !important;
    }
    body:has(#filter_sub) .book_foot .tag_1 {
        width: 100% !important;
        height: auto !important;
        line-height: 1.35 !important;
        font-size: 12.5px !important;
        font-weight: 600 !important;
        color: #1c1e22 !important;
        white-space: normal !important;
        display: -webkit-box !important;
        -webkit-line-clamp: 2 !important;
        -webkit-box-orient: vertical !important;
        overflow: hidden !important;
        text-align: center !important;
        background: transparent !important;
        padding: 0 2px !important;
    }
    /* 下部フッターを浮かんだ Liquid Glass ドックに整形（切れ防止） */
    body:has(#filter_sub) #footer {
        position: fixed !important;
        bottom: max(14px, env(safe-area-inset-bottom)) !important;
        left: 50% !important;
        right: auto !important;
        transform: translateX(-50%) !important;
        width: auto !important;
        max-width: calc(100vw - 24px) !important;
        height: 54px !important;
        padding: 6px 8px !important;
        margin: 0 !important;
        border-radius: 999px !important;
        background: rgba(255, 255, 255, 0.84) !important;
        -webkit-backdrop-filter: blur(24px) saturate(180%) !important;
        backdrop-filter: blur(24px) saturate(180%) !important;
        border: 0.5px solid rgba(0, 0, 0, 0.10) !important;
        box-shadow: 0 10px 30px rgba(0, 0, 0, 0.14) !important;
        display: flex !important;
        align-items: center !important;
        justify-content: center !important;
        gap: 6px !important;
        z-index: 950 !important;
        box-sizing: border-box !important;
    }
    body:has(#filter_sub) #footer > div {
        width: auto !important;
        height: 42px !important;
        margin: 0 !important;
        padding: 0 !important;
        display: flex !important;
        align-items: center !important;
    }
    body:has(#filter_sub) #footer .footer_btn {
        position: static !important;
        width: auto !important;
        min-width: 82px !important;
        height: 40px !important;
        padding: 0 14px !important;
        margin: 0 !important;
        border-radius: 999px !important;
        border: none !important;
        background: transparent !important;
        color: #1c1e22 !important;
        font-size: 13px !important;
        font-weight: 600 !important;
        letter-spacing: 0 !important;
        box-shadow: none !important;
        display: inline-flex !important;
        align-items: center !important;
        justify-content: center !important;
        gap: 7px !important;
        white-space: nowrap !important;
    }
    body:has(#filter_sub) #footer .footer_btn:active {
        background: rgba(0, 0, 0, 0.08) !important;
    }
    body:has(#filter_sub) #footer .fm_img {
        position: static !important;
        width: 26px !important;
        height: 26px !important;
        border-radius: 999px !important;
        background: rgba(10, 115, 224, 0.12) !important;
        display: inline-flex !important;
        align-items: center !important;
        justify-content: center !important;
        margin: 0 !important;
        flex-shrink: 0 !important;
    }
    body:has(#filter_sub) #footer .fm_img svg {
        width: 15px !important;
        height: 15px !important;
        fill: #0a73e0 !important;
    }
    body:has(#filter_sub) #footer .fm_img svg path,
    body:has(#filter_sub) #footer .fm_img svg rect,
    body:has(#filter_sub) #footer .fm_img svg circle {
        fill: #0a73e0 !important;
    }
    """

    /// ダークモード時に紙面・小問ビューアを自然な暗色表示にする CSS（本棚の表紙は反転しない）
    static let darkModeWebCSS = """
    html:has(#contents.contentsPanel),
    body:has(#contents.contentsPanel),
    body:has(#contents.contentsPanel) #app,
    body:has(#contents.contentsPanel) #wrap,
    body:has(#contents.contentsPanel) #wrapContents,
    body:has(#contents.contentsPanel) #contents,
    body:has(#contents.contentsPanel) #outer_contents,
    body:has(#contents.contentsPanel) #pageSet,
    body:has(#contents.contentsPanel) #wrapper,
    body:has(#contents.contentsPanel) #question,
    body:has(#contents.contentsPanel) #quesWrap,
    body:has(#contents.contentsPanel) #container,
    body:has(#contents.contentsPanel) #contentsImgMarginArea {
        background: #141517 !important;
        background-color: #141517 !important;
    }
    body:has(#contents.contentsPanel) img.pageL,
    body:has(#contents.contentsPanel) img.pageR,
    body:has(#contents.contentsPanel) #contentsImgArea,
    body:has(#contents.contentsPanel) .ext1Img img {
        filter: invert(0.92) hue-rotate(180deg) !important;
    }
    body:has(#contents.contentsPanel) #popupContentsLinkList {
        background: #232730 !important;
        color: #f2f4f8 !important;
        border-color: #3a404c !important;
    }
    body:has(#contents.contentsPanel) #popupContentsLinkList a,
    body:has(#contents.contentsPanel) #popupContentsLinkList li {
        color: #f2f4f8 !important;
    }

    /* ダークモード時の本棚ページ（表紙画像は反転しない） */
    html:has(#filter_sub),
    body:has(#filter_sub),
    body:has(#filter_sub) #app {
        background: #141517 !important;
        color: #f2f4f8 !important;
    }
    body:has(#filter_sub) #header {
        background: rgba(20, 21, 23, 0.86) !important;
        border-bottom-color: rgba(255, 255, 255, 0.08) !important;
    }
    body:has(#filter_sub) #filter_sub button.menu_style:not(.select),
    body:has(#filter_sub) .mb_add_icon,
    body:has(#filter_sub) #sort_btn,
    body:has(#filter_sub) #account_acc {
        background: rgba(255, 255, 255, 0.10) !important;
        border-color: rgba(255, 255, 255, 0.12) !important;
        color: #f2f4f8 !important;
    }
    body:has(#filter_sub) .mb_add_icon img {
        filter: invert(1) !important;
    }
    body:has(#filter_sub) .book_textbook {
        background: #1e2025 !important;
        border-color: rgba(255, 255, 255, 0.09) !important;
        box-shadow: 0 6px 18px rgba(0, 0, 0, 0.34) !important;
    }
    body:has(#filter_sub) .book_foot .tag_1 {
        color: #eef1f6 !important;
    }
    body:has(#filter_sub) #footer {
        background: rgba(30, 32, 37, 0.86) !important;
        border-color: rgba(255, 255, 255, 0.12) !important;
        box-shadow: 0 12px 32px rgba(0, 0, 0, 0.48) !important;
    }
    body:has(#filter_sub) #footer .footer_btn {
        color: #f2f4f8 !important;
    }
    body:has(#filter_sub) #footer .footer_btn:active {
        background: rgba(255, 255, 255, 0.12) !important;
    }
    body:has(#filter_sub) #footer .fm_img {
        background: rgba(59, 130, 246, 0.22) !important;
    }
    body:has(#filter_sub) #footer .fm_img svg,
    body:has(#filter_sub) #footer .fm_img svg path,
    body:has(#filter_sub) #footer .fm_img svg rect,
    body:has(#filter_sub) #footer .fm_img svg circle {
        fill: #7cb4ff !important;
    }
    """

    /// #contentsUp を一時的に開いて #popupContentsLinkList の項目を読み取り、すぐ閉じる
    static let readSlideContentsJS = """
    const readItems = () => {
        const list = document.querySelectorAll('#popupContentsLinkList ul li a, #popupContentsLinkList li');
        const out = [];
        const seen = new Set();
        for (const el of list) {
            const a = el.tagName === 'A' ? el : el.querySelector('a');
            const node = a || el;
            const title = (node.textContent || '').replace(/\\s+/g, ' ').trim();
            if (!title || seen.has(title)) continue;
            seen.add(title);
            const href = (a && a.getAttribute('href')) ? a.getAttribute('href').trim() : '';
            out.push({ idx: out.length, title: title, url: href });
        }
        return out;
    };
    const btn = document.querySelector('#contentsUp');
    const wasOpen = !!document.querySelector('#popupContentsLinkList');
    if (!wasOpen) {
        if (!btn) { return { error: 'コンテンツ一覧が見つかりません' }; }
        btn.click();
        for (let i = 0; i < 10; i++) {
            await new Promise(r => setTimeout(r, 30));
            if (document.querySelector('#popupContentsLinkList ul li')) break;
        }
    }
    const items = readItems();
    if (!wasOpen && document.querySelector('#popupContentsLinkList') && btn) {
        btn.click();
    }
    return { items: items };
    """

    /// href が無い項目だけ、#popupContentsLinkList を一瞬開いて該当項目をクリックする
    static let clickSlideContentItemJS = """
    const btn = document.querySelector('#contentsUp');
    const wasOpen = !!document.querySelector('#popupContentsLinkList');
    if (!wasOpen && btn) {
        btn.click();
        for (let i = 0; i < 10; i++) {
            await new Promise(r => setTimeout(r, 30));
            if (document.querySelector('#popupContentsLinkList ul li')) break;
        }
    }
    const links = Array.from(document.querySelectorAll('#popupContentsLinkList ul li a'));
    const target = links[targetIdx];
    if (target) {
        target.click();
        return true;
    }
    if (!wasOpen && document.querySelector('#popupContentsLinkList') && btn) {
        btn.click();
    }
    return false;
    """

    /// #ansTabBox 内の <img alt="指針|答|詳解"> を base64 PNG として取り出す
    static let extractSlideTabImageJS = """
    const box = document.getElementById('ansTabBox');
    if (!box) { return { error: '解答データが見つかりません' }; }
    const imgs = box.querySelectorAll('img[data-name^="tabImg"], img');
    let target = null;
    for (const img of imgs) {
        const alt = (img.getAttribute('alt') || '').trim();
        if (alt === targetLabel && img.src) {
            target = img;
            break;
        }
    }
    if (!target) { return { error: targetLabel + ' の画像が見つかりません' }; }
    if (!target.complete || target.naturalWidth === 0) {
        await new Promise(resolve => {
            target.addEventListener('load', resolve, { once: true });
            target.addEventListener('error', resolve, { once: true });
            setTimeout(resolve, 2500);
        });
    }
    try {
        const c = document.createElement('canvas');
        c.width = target.naturalWidth;
        c.height = target.naturalHeight;
        if (c.width > 0 && c.height > 0) {
            c.getContext('2d').drawImage(target, 0, 0);
            return { dataURL: c.toDataURL('image/png') };
        }
    } catch (e) {}
    try {
        const res = await fetch(target.src, { credentials: 'include' });
        const blob = await res.blob();
        const dataURL = await new Promise((resolve, reject) => {
            const fr = new FileReader();
            fr.onload = () => resolve(fr.result);
            fr.onerror = reject;
            fr.readAsDataURL(blob);
        });
        return { dataURL };
    } catch (e) {
        return { error: String(e) };
    }
    """

    static let readSlideStatus = """
    (function() {
        var clock = document.getElementById('clock');
        var timerText = clock ? (clock.textContent || '').trim() : '';
        var audio = document.querySelector('#stickyheader .timeBox .audio');
        var isPaused = audio ? audio.classList.contains('play') : false;
        var hasContents = !!document.getElementById('contentsUp');
        var availableTabs = [];
        var ansBox = document.getElementById('ansTabBox');
        var box = document.getElementById('BtnBox_LL');
        if (box) {
            var lis = box.querySelectorAll('li[data-text], li.btnBlue');
            for (var i = 0; i < lis.length; i++) {
                var dt = (lis[i].getAttribute('data-text') || '').trim();
                if (dt) {
                    availableTabs.push(dt);
                } else {
                    var img = lis[i].querySelector('img[alt]');
                    var alt = img ? (img.getAttribute('alt') || '').trim() : '';
                    if (alt) { availableTabs.push(alt); }
                }
            }
        }
        if (availableTabs.length === 0 && ansBox) {
            var tImgs = ansBox.querySelectorAll('img[data-name^="tabImg"]');
            for (var j = 0; j < tImgs.length; j++) {
                var ta = (tImgs[j].getAttribute('alt') || '').trim();
                if (ta) { availableTabs.push(ta); }
            }
        }
        return JSON.stringify({
            timerText: timerText,
            isPaused: isPaused,
            hasContents: hasContents,
            availableTabs: availableTabs
        });
    })()
    """

    static let toggleSlideTimer = """
    (function() {
        var btn = document.querySelector('#stickyheader .timeBox .audio')
               || document.querySelector('#stickyheader .timeBox li > div')
               || document.querySelector('#stickyheader .timeBox');
        if (!btn) { return 'not_found'; }
        btn.click();
        return 'ok';
    })()
    """

    static let clickSlideContents = """
    (function() {
        var btn = document.getElementById('contentsUp');
        if (!btn) { return 'not_found'; }
        btn.click();
        return 'ok';
    })()
    """

    static let readTOCEntries = """
    (function() {
        var root = document.getElementById('indexList');
        if (!root) { return '[]'; }
        var items = [];
        var h4Idx = 0;
        var liIdx = 0;
        var chapters = root.children;
        for (var i = 0; i < chapters.length; i++) {
            var ch = chapters[i];
            var h3 = ch.querySelector(':scope > h3');
            if (h3) {
                var ct = (h3.textContent || '').trim();
                if (ct) {
                    items.push({ kind: 'chapter', title: ct, page: '', tag: '', idx: -1 });
                }
            }
            var kids = ch.children;
            for (var j = 0; j < kids.length; j++) {
                var el = kids[j];
                if (el.tagName === 'H4') {
                    var pageEl = el.lastElementChild;
                    var pageTxt = pageEl && pageEl !== el.firstElementChild ? (pageEl.textContent || '').trim() : '';
                    var titleTxt = el.firstElementChild ? (el.firstElementChild.textContent || '').trim() : (el.textContent || '').trim();
                    items.push({ kind: 'section', title: titleTxt, page: pageTxt, tag: 'h4', idx: h4Idx });
                    h4Idx++;
                } else if (el.tagName === 'UL') {
                    var subLis = el.querySelectorAll(':scope > li');
                    for (var k = 0; k < subLis.length; k++) {
                        var sub = subLis[k];
                        var sp = sub.lastElementChild;
                        var spTxt = sp && sp !== sub.firstElementChild ? (sp.textContent || '').trim() : '';
                        var stTxt = sub.firstElementChild ? (sub.firstElementChild.textContent || '').trim() : (sub.textContent || '').trim();
                        items.push({ kind: 'item', title: stTxt, page: spTxt, tag: 'subli', idx: liIdx });
                        liIdx++;
                    }
                }
            }
        }
        return JSON.stringify(items);
    })()
    """

    static func clickTOCEntry(tag: String, idx: Int) -> String {
        let query = (tag == "h4") ? "#indexList > li > h4" : "#indexList > li > ul > li"
        return """
        (function() {
            var els = document.querySelectorAll('\(query)');
            var el = els[\(idx)];
            if (!el) { return 'not_found'; }
            el.click();
            return 'ok';
        })()
        """
    }

    /// 構造化問題 DB のキャッシュ（または fetch）で指定 pageId が実在するか確認し、
    /// 大文字小文字違いがあれば正規 pageId を返し、該当ページ番号も併せて返す。
    static let verifySlidePageIdJS = """
    const id = String(bookID || '').trim();
    const sub = String(bookSub || '').trim();
    const pid = String(pageID || '').trim();
    if (!id || !sub || !pid) {
        return { hasQuesDB: false, exists: true, canonicalPageId: pid, pageNum: 0 };
    }
    const cacheKey = sub + '/' + id;
    if (!window.__svpQuesCache) { window.__svpQuesCache = {}; }
    let qData = window.__svpQuesCache[cacheKey];
    if (qData === undefined) {
        qData = null;
        const qTemplates = Array.isArray(structuredPaths) ? structuredPaths : [];
        const candidates = qTemplates.map(t => String(t).replace('{sub}', encodeURIComponent(sub)).replace('{id}', encodeURIComponent(id)));
        for (const url of candidates) {
            try {
                const res = await fetch(url, { credentials: 'include' });
                if (res.ok) {
                    qData = await res.json();
                    break;
                }
            } catch (e) {}
        }
        window.__svpQuesCache[cacheKey] = qData;
    }
    if (!qData || !qData.nodes || typeof qData.nodes !== 'object') {
        return { hasQuesDB: false, exists: true, canonicalPageId: pid, pageNum: 0 };
    }
    const extractPage = (pg) => {
        if (!pg || typeof pg !== 'object') return 0;
        const raw = pg.page || pg.page_no || pg.pageNum || pg.textbook_page || pg.textbookPage || pg.p || pg.disp_page || pg.display_page || '';
        const rm = String(raw || '').match(/^(\\d{1,4})\\s*[-–〜~\\/]\\s*(\\d{1,4})$/);
        if (rm) {
            const pA = parseInt(rm[1], 10);
            const pB = parseInt(rm[2], 10);
            const sideHint = String(pg.side || pg.pos || pg.lr || pg.position || '').toLowerCase();
            if (sideHint === 'right' || sideHint === 'r' || pg.is_right === true) return Math.max(pA, pB);
            if (sideHint === 'left' || sideHint === 'l' || pg.is_left === true) return Math.min(pA, pB);
            return pA;
        }
        const n = parseInt(String(raw), 10);
        if (!isNaN(n) && n > 0) return n;
        const ep = parseInt(String(pg.right_page || pg.page_end || pg.end_page || ''), 10);
        return (!isNaN(ep) && ep > 0) ? ep : 0;
    };
    const pidLower = pid.toLowerCase();
    let ciMatch = null;
    for (const pages of Object.values(qData.nodes)) {
        if (!pages || typeof pages !== 'object') continue;
        if (Object.prototype.hasOwnProperty.call(pages, pid)) {
            return { hasQuesDB: true, exists: true, canonicalPageId: pid, pageNum: extractPage(pages[pid]) };
        }
        if (!ciMatch) {
            for (const [k, pg] of Object.entries(pages)) {
                if (k.toLowerCase() === pidLower) {
                    ciMatch = { key: k, pageNum: extractPage(pg) };
                    break;
                }
            }
        }
    }
    if (ciMatch) {
        return { hasQuesDB: true, exists: true, canonicalPageId: ciMatch.key, pageNum: ciMatch.pageNum };
    }
    return { hasQuesDB: true, exists: false, canonicalPageId: '', pageNum: 0 };
    """

    /// 目次 JSON を直接 fetch して TOCEntry 互換配列で返す（紙面ビューア未読込の画面でも即表示可能）。
    static let fetchTOCJSONJS = """
    const params = new URLSearchParams(window.location.search);
    const sub = String(params.get('sub') || fallbackSub || '').trim();
    const id = String(params.get('id') || fallbackBookID || '').trim();
    if (!sub || !id) {
        return [];
    }
    const cacheKey = sub + '/' + id;
    if (!window.__svpTOCCache) { window.__svpTOCCache = {}; }
    let data = window.__svpTOCCache[cacheKey];
    if (data === undefined) {
        data = null;
        const tTemplates = Array.isArray(indexPaths) ? indexPaths : [];
        const candidates = tTemplates.map(t => String(t).replace('{sub}', encodeURIComponent(sub)).replace('{id}', encodeURIComponent(id)));
        for (const url of candidates) {
            try {
                const res = await fetch(url, { credentials: 'include' });
                if (res.ok) {
                    data = await res.json();
                    break;
                }
            } catch (e) {}
        }
        window.__svpTOCCache[cacheKey] = data;
    }
    if (!data || typeof data !== 'object') {
        return [];
    }
    const items = [];
    const parts = Array.isArray(data.part) ? data.part : [];
    for (const partTitle of parts) {
        const pt = String(partTitle || '').trim();
        if (pt) {
            items.push({ kind: 'chapter', title: pt, page: '', tag: 'json', idx: -1 });
        }
        const secMap = data[partTitle];
        if (!secMap || typeof secMap !== 'object') continue;
        for (const [rawKey, val] of Object.entries(secMap)) {
            if (rawKey === 'another' || !val || typeof val !== 'object') continue;
            const segs = String(rawKey).split('<>').map(s => s.trim()).filter(Boolean);
            const label = segs.join(' ');
            const p0 = (Array.isArray(val.page) && val.page.length > 0) ? parseInt(String(val.page[0]), 10) : 0;
            const hasP0 = (!isNaN(p0) && p0 > 0);
            if (label) {
                items.push({
                    kind: 'section',
                    title: label,
                    page: hasP0 ? ('p.' + p0) : '',
                    tag: hasP0 ? 'jump' : '',
                    idx: hasP0 ? p0 : -1
                });
            }
            if (val.contentsName && typeof val.contentsName === 'object') {
                for (const [subTitle, subPage] of Object.entries(val.contentsName)) {
                    const st = String(subTitle || '').trim();
                    if (!st) continue;
                    const sp = parseInt(String(subPage), 10);
                    const hasSP = (!isNaN(sp) && sp > 0);
                    items.push({
                        kind: 'item',
                        title: st,
                        page: hasSP ? ('p.' + sp) : '',
                        tag: hasSP ? 'jump' : '',
                        idx: hasSP ? sp : -1
                    });
                }
            }
        }
    }
    return items;
    """

    /// 構造化問題 DBを最優先で検索し、無い教材だけ text search JSON にフォールバック
    static let searchProblemJSONJS = """
    const params = new URLSearchParams(window.location.search);
    const sub = params.get('sub') || '';
    const id = params.get('id') || '';
    if (!sub || !id) {
        return { error: '教材IDを取得できませんでした（本を開いてからお試しください）' };
    }
    const norm = s => String(s || '')
        .replace(/[！-～]/g, ch => String.fromCharCode(ch.charCodeAt(0) - 0xFEE0))
        .replace(/　/g, ' ')
        .replace(/\\s+/g, '');
    const q = norm(rawQuery);
    if (!q) { return { hits: [] }; }
    const cacheKey = sub + '/' + id;
    if (!window.__svpQuesCache) { window.__svpQuesCache = {}; }
    if (!window.__svpSearchCache) { window.__svpSearchCache = {}; }

    // 1) 構造化問題 DB（AppConfig.structuredSearchJSONPaths）を試す
    let qData = window.__svpQuesCache[cacheKey];
    if (qData === undefined) {
        qData = null;
        const qTemplates = Array.isArray(structuredPaths) ? structuredPaths : [];
        const qUrls = qTemplates.map(t => String(t).replace('{sub}', encodeURIComponent(sub)).replace('{id}', encodeURIComponent(id)));
        for (const url of qUrls) {
            try {
                const res = await fetch(url, { credentials: 'include' });
                if (res.ok) {
                    qData = await res.json();
                    break;
                }
            } catch (e) {}
        }
        window.__svpQuesCache[cacheKey] = qData;
    }

    if (qData && qData.nodes) {
        const nodeLabelMap = {};
        if (Array.isArray(qData.chapters)) {
            for (const ch of qData.chapters) {
                const chName = (ch && ch.name) ? String(ch.name) : '';
                if (Array.isArray(ch && ch.nodes)) {
                    for (const pair of ch.nodes) {
                        if (Array.isArray(pair) && pair.length >= 2) {
                            const nLabel = String(pair[0] || '');
                            const nId = String(pair[1] || '');
                            nodeLabelMap[nId] = chName ? (chName + ' / ' + nLabel) : nLabel;
                        }
                    }
                }
            }
        }
        const hits = [];
        for (const [nodeId, pages] of Object.entries(qData.nodes)) {
            if (!pages || typeof pages !== 'object') continue;
            const section = nodeLabelMap[nodeId] || '';
            for (const [pageId, pg] of Object.entries(pages)) {
                if (!pg || typeof pg !== 'object') continue;
                const parents = (pg.questions && Array.isArray(pg.questions.parents))
                    ? pg.questions.parents.map(x => String(x || '')).filter(Boolean)
                    : [];
                const title = parents[0] || '';
                const allLabels = parents.join(' ');
                const hay = norm(title + ' ' + allLabels);
                const pos = hay.indexOf(q);
                if (pos === -1) continue;
                const nTitle = norm(title);
                const isExactEnd = nTitle.endsWith(q) || nTitle === q;
                const before = pos > 0 ? hay[pos - 1] : ' ';
                const after = pos + q.length < hay.length ? hay[pos + q.length] : ' ';
                const digitExact = !(/[0-9]/.test(q) && (/[0-9]/.test(before) || /[0-9]/.test(after)));
                const rawPage = pg.page || pg.page_no || pg.pageNum || pg.textbook_page || pg.textbookPage || pg.p || pg.disp_page || pg.display_page || '';
                let validPage = 0;
                const rangeMatch = String(rawPage || '').match(/^(\\d{1,4})\\s*[-–〜~\\/]\\s*(\\d{1,4})$/);
                if (rangeMatch) {
                    const pA = parseInt(rangeMatch[1], 10);
                    const pB = parseInt(rangeMatch[2], 10);
                    const sideHint = String(pg.side || pg.pos || pg.lr || pg.position || '').toLowerCase();
                    if (sideHint === 'right' || sideHint === 'r' || pg.is_right === true) {
                        validPage = Math.max(pA, pB);
                    } else if (sideHint === 'left' || sideHint === 'l' || pg.is_left === true) {
                        validPage = Math.min(pA, pB);
                    } else {
                        validPage = pA;
                    }
                } else {
                    const pnum = parseInt(String(rawPage), 10);
                    validPage = (!isNaN(pnum) && pnum > 0) ? pnum : 0;
                }
                if (validPage === 0) {
                    const endRaw = pg.right_page || pg.page_end || pg.end_page || '';
                    const ep = parseInt(String(endRaw), 10);
                    if (!isNaN(ep) && ep > 0) validPage = ep;
                }
                const slideURL = slideViewerPath ? (window.location.origin + slideViewerPath + '?id=' + encodeURIComponent(id) + '&sub=' + encodeURIComponent(sub) + '#page=' + encodeURIComponent(pageId)) : '';
                hits.push({
                    title: title || pageId,
                    pageNum: validPage,
                    pageLabel: validPage > 0 ? ('P' + validPage) : '小問',
                    slideURL: slideURL,
                    snippet: section,
                    score: (nTitle === q ? 0 : (isExactEnd && digitExact ? 1 : (digitExact ? 2 : 3))),
                    order: validPage || 99999
                });
            }
        }
        hits.sort((a, b) => {
            if (a.score !== b.score) return a.score - b.score;
            if (a.order !== b.order) return a.order - b.order;
            return a.title.localeCompare(b.title, 'ja');
        });
        if (hits.length > 0) {
            return { hits: hits.slice(0, 40), totalFound: hits.length, source: 'ques' };
        }
        // 問題DBはあったが0件のときだけ、念のため text search JSON も続けて確認する
    }

    // 2) フォールバック: 全文テキスト検索 JSON（AppConfig.textSearchJSONPaths）
    let data = window.__svpSearchCache[cacheKey];
    if (data === undefined) {
        data = null;
        const tTemplates = Array.isArray(textPaths) ? textPaths : [];
        const candidates = tTemplates.map(t => String(t).replace('{sub}', encodeURIComponent(sub)).replace('{id}', encodeURIComponent(id)));
        for (const url of candidates) {
            try {
                const res = await fetch(url, { credentials: 'include' });
                if (res.ok) {
                    data = await res.json();
                    break;
                }
            } catch (e) {}
        }
        window.__svpSearchCache[cacheKey] = data;
    }
    if (!data || !data.search_list) {
        if (qData && qData.nodes) {
            return { hits: [], totalFound: 0, source: 'ques' };
        }
        return { error: 'この教材の検索データを読み込めませんでした' };
    }
    const list = data.search_list;
    const keys = Object.keys(list).sort((a, b) => (parseInt(a, 10) || 0) - (parseInt(b, 10) || 0));
    const hits = [];
    for (const k of keys) {
        const raw = (list[k] && list[k].search) ? String(list[k].search) : '';
        if (!raw) continue;
        const nRaw = norm(raw);
        const pos = nRaw.indexOf(q);
        if (pos === -1) continue;
        const before = pos > 0 ? nRaw[pos - 1] : ' ';
        const after = pos + q.length < nRaw.length ? nRaw[pos + q.length] : ' ';
        const exact = !(/[0-9]/.test(q) && (/[0-9]/.test(before) || /[0-9]/.test(after)));
        const snipStart = Math.max(0, pos - 12);
        const snip = nRaw.slice(snipStart, pos + q.length + 26);
        const pnum = parseInt(k, 10);
        if (!isNaN(pnum) && pnum > 0) {
            hits.push({
                title: (snipStart > 0 ? '…' : '') + snip,
                pageNum: pnum,
                pageLabel: 'P' + pnum,
                slideURL: '',
                snippet: '',
                exact: exact
            });
        }
    }
    hits.sort((a, b) => {
        if (a.exact !== b.exact) return a.exact ? -1 : 1;
        return a.pageNum - b.pageNum;
    });
    return { hits: hits.slice(0, 40), totalFound: hits.length, source: 'search' };
    """

    /// ジャンプ後の実際の表示ページ（見開き・単ページ・左右方向）を確認し、
    /// 右半分ページで1ページ前が見えているズレを補正／右半分へ自動スクロールする
    static func verifyAndAlignPageJS(targetPage: Int, allowStepAdvance: Bool) -> String {
        return """
        (function() {
            var target = \(targetPage);
            var allowStep = \(allowStepAdvance ? "true" : "false");

            function parseRange(txt) {
                var s = String(txt || '').replace(/[！-～]/g, function(ch) {
                    return String.fromCharCode(ch.charCodeAt(0) - 0xFEE0);
                }).trim();
                var rm = s.match(/(\\d{1,4})\\s*[-–〜~\\/]\\s*(\\d{1,4})/);
                if (rm) {
                    var a = parseInt(rm[1], 10);
                    var b = parseInt(rm[2], 10);
                    if (!isNaN(a) && !isNaN(b) && a > 0 && b > 0 && a !== b) {
                        return { kind: 'spread', left: a, right: b };
                    }
                }
                var sm = s.match(/^(\\d{1,4})$/);
                if (sm) {
                    var n = parseInt(sm[1], 10);
                    if (!isNaN(n) && n > 0) {
                        return { kind: 'single', page: n };
                    }
                }
                return null;
            }

            var input = document.querySelector('#pageNumJump input');
            var info = input ? parseRange(input.value) : null;
            if (!info) {
                var labelEls = document.querySelectorAll('#pageNumJump, .page_num, .page-num, .pageNum, [data-current-page]');
                for (var i = 0; i < labelEls.length; i++) {
                    var txt = labelEls[i].getAttribute('data-current-page') || labelEls[i].textContent || '';
                    info = parseRange(txt);
                    if (info) break;
                }
            }
            var hashMatch = (window.location.hash || '').match(/page=(\\d+)/);
            var hashPage = hashMatch ? parseInt(hashMatch[1], 10) : 0;
            var isRTL = (document.documentElement.getAttribute('dir') || '').toLowerCase() === 'rtl'
                || (document.body && getComputedStyle(document.body).direction === 'rtl');

            function findHorizontalScroller() {
                var best = null;
                var bestOverflow = 0;
                var candidates = document.querySelectorAll('div, main, section, #viewer, #contents, .viewer');
                for (var i = 0; i < candidates.length; i++) {
                    var el = candidates[i];
                    var ov = el.scrollWidth - el.clientWidth;
                    if (ov > 24 && el.clientHeight > 150 && ov > bestOverflow) {
                        var style = getComputedStyle(el);
                        if (style.overflowX === 'auto' || style.overflowX === 'scroll' || el === document.scrollingElement) {
                            best = el;
                            bestOverflow = ov;
                        }
                    }
                }
                if (!best && document.scrollingElement && document.scrollingElement.scrollWidth - document.scrollingElement.clientWidth > 24) {
                    best = document.scrollingElement;
                }
                return best;
            }

            function panToSide(side) {
                var sc = findHorizontalScroller();
                if (!sc) return false;
                var maxX = Math.max(0, sc.scrollWidth - sc.clientWidth);
                if (maxX <= 12) return false;
                sc.scrollTo({ left: (side === 'right') ? maxX : 0, behavior: 'smooth' });
                return true;
            }

            function clickForwardButton() {
                var sel = isRTL
                    ? ['#BtnBox_LH a', '#BtnBox_LH', '[title*="次"]', '[aria-label*="次"]']
                    : ['#BtnBox_RH a', '#BtnBox_RH', '[title*="次"]', '[aria-label*="次"]'];
                for (var i = 0; i < sel.length; i++) {
                    var btn = document.querySelector(sel[i]);
                    if (btn) { btn.click(); return true; }
                }
                return false;
            }

            // ケース1: 見開き表示（例: "232-233" または "233-232"）
            if (info && info.kind === 'spread') {
                if (info.left === target) {
                    return panToSide('left') ? 'panned_left' : 'spread_ok_left';
                }
                if (info.right === target) {
                    return panToSide('right') ? 'panned_right' : 'spread_ok_right';
                }
                // 見開きペア全体が1ページ前にズレている場合（例: 230-231 で target=232 or 233）
                if (allowStep && Math.max(info.left, info.right) === target - 1) {
                    return clickForwardButton() ? 'stepped_forward_spread' : 'need_step';
                }
                return 'spread_other:' + info.left + '-' + info.right;
            }

            // ケース2: 単ページ表記だが 1ページ前（例: 232）に落ちている
            var shown = (info && info.kind === 'single') ? info.page : hashPage;
            if (shown === target - 1) {
                var sc = findHorizontalScroller();
                if (sc && sc.scrollWidth > sc.clientWidth * 1.18) {
                    // 実際には見開きの左半分が表示されている状態 → 右半分へ寄せる
                    return panToSide(isRTL ? 'left' : 'right') ? 'panned_spread_fallback' : 'wide_spread_no_scroll';
                }
                if (allowStep) {
                    // 本当に単ページで1つ前だった場合のみ1回だけ次ページへ進める
                    return clickForwardButton() ? 'stepped_forward_single' : 'single_behind';
                }
                return 'single_behind';
            }

            return 'ok:' + (shown || 0);
        })()
        """
    }

    /// スライドビューアのローダー (#loader-bg / #loader) がまだ表示されているか。
    /// 表示中なら 'visible'、消えている／存在しないなら 'gone' を返す。
    static let slideLoaderVisibleJS = """
    (function() {
        var el = document.getElementById('loader-bg') || document.getElementById('loader');
        if (!el) return 'gone';
        var cs = getComputedStyle(el);
        if (cs.display === 'none' || cs.visibility === 'hidden' || parseFloat(cs.opacity) === 0) return 'gone';
        return 'visible';
    })()
    """

    /// ローダー表示状態・document.readyState・背後のコンテンツ有無を JSON で返す。
    static let inspectSlideLoaderJS = """
    (function() {
        var el = document.getElementById('loader-bg') || document.getElementById('loader');
        var loaderVisible = false;
        if (el) {
            var cs = getComputedStyle(el);
            loaderVisible = (cs.display !== 'none' && cs.visibility !== 'hidden' && parseFloat(cs.opacity) > 0);
        }
        var header = document.getElementById('stickyheader');
        var hasHeader = Boolean(header && header.getBoundingClientRect().height > 10);
        var hasVisibleCanvas = Array.prototype.slice.call(document.querySelectorAll('canvas')).some(function(c) {
            var r = c.getBoundingClientRect();
            return r.width > 40 && r.height > 40;
        });
        var hasContentImage = Array.prototype.slice.call(document.querySelectorAll('img')).some(function(img) {
            if (img.closest('#loader-bg') || img.closest('#loader')) return false;
            var r = img.getBoundingClientRect();
            return r.width > 60 && r.height > 60 && img.complete && img.naturalWidth > 0;
        });
        var hasContent = hasHeader || hasVisibleCanvas || hasContentImage;
        return JSON.stringify({
            loaderVisible: loaderVisible,
            readyState: document.readyState || '',
            hasContent: hasContent
        });
    })()
    """

    /// 固まって残ったローダー (#loader-bg / #loader) を安全に非表示にする。
    static let forceHideSlideLoaderJS = """
    (function() {
        ['loader-bg', 'loader'].forEach(function(id) {
            var el = document.getElementById(id);
            if (!el) return;
            el.style.display = 'none';
            el.style.visibility = 'hidden';
            el.style.opacity = '0';
            el.style.pointerEvents = 'none';
        });
        return 'hidden';
    })()
    """

    /// ページジャンプ直後にページ先頭がアプリの上部バーに隠れないよう、
    /// スクロール位置のみを上部バー分だけ上へずらす。
    /// DOM の paddingTop を恒久的に書き換えるとズーム・リサイズ・切替時に余白が崩れるため触らない。
    static func ensurePageTopVisibleJS(topInset: CGFloat) -> String {
        let inset = max(0, topInset)
        return """
        (function() {
            var inset = \(inset);
            if (!(inset > 0)) return 'no_inset';
            var sc = document.scrollingElement;
            if (!sc || (sc.scrollHeight - sc.clientHeight) <= 24) return 'no_doc_scroll';
            if (sc.scrollTop > 0) {
                var next = Math.max(0, sc.scrollTop - inset);
                if (next !== sc.scrollTop) {
                    sc.scrollTo({ top: next, behavior: 'auto' });
                    return 'scrolled_up:' + next;
                }
            }
            return 'ok';
        })()
        """
    }

    static func jumpToPage(pageNumber: Int) -> String {
        return """
        (function() {
            // スライドビューア上で #page=<数値> へ遷移すると DB 不在で画面が壊れるため拒否する
            if (String(window.location.pathname || '').toLowerCase().indexOf('slide') !== -1) {
                return 'is_slide';
            }
            var input = document.querySelector('#pageNumJump input');
            if (input) {
                var wasReadonly = input.hasAttribute('readonly');
                if (wasReadonly) { input.removeAttribute('readonly'); }
                var setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value');
                if (setter && setter.set) {
                    setter.set.call(input, '\(pageNumber)');
                } else {
                    input.value = '\(pageNumber)';
                }
                input.dispatchEvent(new Event('input', { bubbles: true }));
                input.dispatchEvent(new KeyboardEvent('keyup', {
                    key: 'Enter',
                    code: 'Enter',
                    keyCode: 13,
                    which: 13,
                    bubbles: true,
                    cancelable: true
                }));
                if (wasReadonly) { input.setAttribute('readonly', ''); }
                return 'ok';
            }
            // フォールバック: URL ハッシュで再読み込み
            var base = window.location.href.split('#')[0];
            window.location.href = base + '#page=\(pageNumber)';
            window.location.reload();
            return 'reloaded';
        })()
        """
    }

    static var clickTableOfContents: String {
        return """
        (function() {
            var selectors = [
                '#toolbarArea img[alt="目次"]',
                '#toolbarArea img[title="目次"]',
                'img[alt="目次"]',
                'img[title="目次"]',
                '[aria-label="目次"]'
            ];
            var found = null;
            for (var s = 0; s < selectors.length; s++) {
                var el = document.querySelector(selectors[s]);
                if (el) {
                    found = el.closest('li') || el;
                    break;
                }
            }
            if (!found) { return 'not_found'; }
            \(tapElementWithHammer("found"))
            return 'ok';
        })()
        """
    }

    static func tapElementWithHammer(_ targetVar: String) -> String {
        return """
        var rect = \(targetVar).getBoundingClientRect();
        var cx = Math.max(1, rect.left + rect.width / 2);
        var cy = Math.max(1, rect.top + rect.height / 2);
        if (typeof window.PointerEvent === 'function') {
            var baseOpts = {
                bubbles: true, cancelable: true, composed: true, view: window,
                pointerId: 1, pointerType: 'touch', isPrimary: true,
                button: 0, clientX: cx, clientY: cy, screenX: cx, screenY: cy,
                width: 1, height: 1
            };
            \(targetVar).dispatchEvent(new PointerEvent('pointerdown', Object.assign({}, baseOpts, { buttons: 1, pressure: 0.5 })));
            \(targetVar).dispatchEvent(new PointerEvent('pointerup', Object.assign({}, baseOpts, { buttons: 0, pressure: 0 })));
        } else {
            \(targetVar).click();
        }
        """
    }

    static func clickSlideControl(label: String) -> String {
        let lit = jsStringLiteral(label)
        return """
        (function() {
            var targetLabel = \(lit);
            var box = document.getElementById('BtnBox_LL');
            if (!box) { return 'no_box'; }

            // Hammer.js (v-hammer:tap) は <li class="btnBlue" data-text="..."> に付いている
            var target = null;
            var lis = box.querySelectorAll('li[data-text], li.btnBlue');
            for (var i = 0; i < lis.length; i++) {
                var dt = (lis[i].getAttribute('data-text') || '').trim();
                if (dt === targetLabel || (lis[i].textContent || '').trim().indexOf(targetLabel) !== -1) {
                    target = lis[i];
                    break;
                }
            }
            if (!target) {
                var imgs = box.querySelectorAll('img');
                for (var j = 0; j < imgs.length; j++) {
                    var alt = (imgs[j].getAttribute('alt') || imgs[j].getAttribute('title') || '').trim();
                    if (alt === targetLabel) {
                        target = imgs[j].closest('li') || imgs[j];
                        break;
                    }
                }
            }
            if (!target) { return 'not_found'; }

            // Hammer.js は .click() では反応せず PointerEvent (pointerdown -> pointerup) で tap 判定する
            var rect = target.getBoundingClientRect();
            var cx = Math.max(1, rect.left + rect.width / 2);
            var cy = Math.max(1, rect.top + rect.height / 2);
            if (typeof window.PointerEvent === 'function') {
                var downOpts = {
                    bubbles: true,
                    cancelable: true,
                    composed: true,
                    view: window,
                    pointerId: 1,
                    pointerType: 'touch',
                    isPrimary: true,
                    button: 0,
                    buttons: 1,
                    clientX: cx,
                    clientY: cy,
                    screenX: cx,
                    screenY: cy,
                    width: 1,
                    height: 1,
                    pressure: 0.5
                };
                var upOpts = {
                    bubbles: true,
                    cancelable: true,
                    composed: true,
                    view: window,
                    pointerId: 1,
                    pointerType: 'touch',
                    isPrimary: true,
                    button: 0,
                    buttons: 0,
                    clientX: cx,
                    clientY: cy,
                    screenX: cx,
                    screenY: cy,
                    width: 1,
                    height: 1,
                    pressure: 0
                };
                target.dispatchEvent(new PointerEvent('pointerdown', downOpts));
                target.dispatchEvent(new PointerEvent('pointerup', upOpts));
            } else {
                target.click();
            }
            return 'ok';
        })()
        """
    }

    static func clickSlideNav(isNext: Bool) -> String {
        let viewerID = isNext ? "nextP2" : "prevP"
        let boxID = isNext ? "BtnBox_RH" : "BtnBox_LH"
        return """
        (function() {
            // slide viewer は <li id="prevP" class="slideview"><a onClick></a></li>
            // viewer.html は <li id="prevP" onPointerup>（中に <a> が無い）
            var li = document.getElementById('\(viewerID)');
            if (li) {
                var a = li.querySelector('a');
                if (a) {
                    a.click();
                } else {
                    \(tapElementWithHammer("li"))
                }
                return 'ok';
            }
            var box = document.getElementById('\(boxID)');
            if (!box) { return 'no_box'; }
            var target = box.querySelector('a, img, button') || box;
            target.click();
            return 'ok';
        })()
        """
    }

    static var closeSlideDrawer: String {
        return """
    (function() {
        var box = document.getElementById('BtnBox_LL');
        if (box) {
            var active = box.querySelector('li.btnBlue.active');
            if (active) {
                \(tapElementWithHammer("active"))
                return 'ok';
            }
        }
        var ans = document.getElementById('ansTabBox');
        if (!ans) { return 'no_box'; }
        var toggle = ans.querySelector('label.zoomBtn') || ans.querySelector('img.downup');
        if (toggle) {
            toggle.click();
            return 'ok';
        }
        return 'no_toggle';
    })()
    """
    }

    /// Swift の文字列を JavaScript の文字列リテラルにする（JSON エンコード）
    static func jsStringLiteral(_ value: String) -> String {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(value), let string = String(data: data, encoding: .utf8) {
            return string
        }
        return "\"\""
    }

    static func focusCSSUserScript(css: String) -> String {
        let literal = jsStringLiteral(css)
        return """
        (function() {
            var ID = '\(styleElementID)';
            function apply() {
                var el = document.getElementById(ID);
                if (!el) {
                    el = document.createElement('style');
                    el.id = ID;
                    (document.head || document.documentElement).appendChild(el);
                }
                el.textContent = \(literal);
            }
            apply();
            if (document.readyState === 'loading') {
                document.addEventListener('DOMContentLoaded', apply);
                window.addEventListener('load', apply);
            }
        })();
        """
    }

    static func applyFocusCSS(css: String) -> String {
        let literal = jsStringLiteral(css)
        return """
        (function() {
            var el = document.getElementById('\(styleElementID)');
            if (!el) {
                el = document.createElement('style');
                el.id = '\(styleElementID)';
                (document.head || document.documentElement).appendChild(el);
            }
            el.textContent = \(literal);
        })();
        """
    }

    static let removeFocusCSS = """
    (function() {
        var el = document.getElementById('\(styleElementID)');
        if (el && el.parentNode) { el.parentNode.removeChild(el); }
    })();
    """

    static let resolveSlideTextbookPageJS = #"""
    const paths = (typeof structuredPaths !== 'undefined' && Array.isArray(structuredPaths)) ? structuredPaths : [];
    const params = new URLSearchParams(window.location.search || '');
    const id = params.get('id') || '';
    const sub = params.get('sub') || '';
    const hash = window.location.hash || '';
    const hm = hash.match(/page=([^&]+)/);
    const pageId = hm ? decodeURIComponent(hm[1]) : '';

    function parsePageObj(pg) {
        if (!pg || typeof pg !== 'object') return 0;
        const raw = pg.page || pg.page_no || pg.pageNum || pg.textbook_page || pg.textbookPage || pg.p || pg.disp_page || pg.display_page || '';
        const rm = String(raw || '').match(/^(\d{1,4})\s*[-–〜~\/]\s*(\d{1,4})$/);
        if (rm) {
            const pA = parseInt(rm[1], 10);
            const pB = parseInt(rm[2], 10);
            const sideHint = String(pg.side || pg.pos || pg.lr || pg.position || '').toLowerCase();
            if (sideHint === 'right' || sideHint === 'r' || pg.is_right === true) return Math.max(pA, pB);
            if (sideHint === 'left' || sideHint === 'l' || pg.is_left === true) return Math.min(pA, pB);
            return pA;
        }
        const n = parseInt(String(raw || ''), 10);
        if (!isNaN(n) && n > 0) return n;
        const endRaw = pg.right_page || pg.page_end || pg.end_page || '';
        const ep = parseInt(String(endRaw || ''), 10);
        return (!isNaN(ep) && ep > 0) ? ep : 0;
    }

    function parsePageVal(raw) {
        const n = parseInt(String(raw || ''), 10);
        return (!isNaN(n) && n > 0) ? n : 0;
    }

    if (id && sub && pageId && paths.length > 0) {
        // searchProblemJSONJS と同じキャッシュ・同じキー（sub + '/' + id）を共有する
        window.__svpQuesCache = window.__svpQuesCache || {};
        const cacheKey = sub + '/' + id;
        let qData = window.__svpQuesCache[cacheKey];
        if (qData === undefined) {
            qData = null;
            for (const tpl of paths) {
                if (!tpl) continue;
                const url = String(tpl).replaceAll('{sub}', encodeURIComponent(sub)).replaceAll('{id}', encodeURIComponent(id));
                try {
                    const r = await fetch(url, { credentials: 'include' });
                    if (r.ok) {
                        const j = await r.json();
                        if (j && ((j.nodes && typeof j.nodes === 'object') || (j.pages && typeof j.pages === 'object'))) {
                            qData = j;
                            break;
                        }
                    }
                } catch (e) {}
            }
            window.__svpQuesCache[cacheKey] = qData;
        }
        // 1) 正スキーマ: qData.nodes[nodeId][pageId]
        if (qData && qData.nodes && typeof qData.nodes === 'object') {
            for (const [, pages] of Object.entries(qData.nodes)) {
                if (!pages || typeof pages !== 'object') continue;
                if (pages[pageId]) {
                    const found = parsePageObj(pages[pageId]);
                    if (found > 0) return found;
                }
            }
        }
        // 2) 互換スキーマ: qData.pages[pageId]
        if (qData && qData.pages && qData.pages[pageId]) {
            const found = parsePageObj(qData.pages[pageId]);
            if (found > 0) return found;
        }
    }

    // フォールバック: 現在アクティブなスライドの明示的なページ番号属性のみを読む（見出し等の本文数字誤爆を防止）
    const nodes = document.querySelectorAll('.page_num, .page-num, .pageNum, .active [data-current-page], [data-current-page]');
    for (const el of nodes) {
        const dp = parsePageVal((el.getAttribute && el.getAttribute('data-current-page')) || '');
        if (dp > 0) return dp;
        const txt = String(el.textContent || '').trim();
        const m = txt.match(/^(?:[Pp]\.?\s*(\d{1,4})|(\d{1,4})\s*ページ)$/);
        if (m) {
            const n = parsePageVal(m[1] || m[2]);
            if (n > 0) return n;
        }
    }
    return 0;
    """#

    static let scrapeBookshelfJS = """
    (function() {
        var href = (location.href || '').toLowerCase();
        var hasPasswordInput = !!document.querySelector('input[type="password"]');
        var isLoginLikeURL = /\\/(login|signin|sign_in|auth|sso|oauth|logout)(\\b|\\/|\\?|$)/.test(href)
            || href.indexOf('accounts.google.') !== -1
            || href.indexOf('login.microsoftonline.') !== -1;
        if (hasPasswordInput || isLoginLikeURL) {
            return JSON.stringify({ isBookshelf: false, forceClear: true });
        }
        var filterWrap = document.getElementById('filter_sub');
        var cards = document.querySelectorAll('.book_textbook');
        if (!filterWrap && (!cards || cards.length === 0)) {
            return JSON.stringify({ isBookshelf: false, forceClear: false });
        }
        var filters = [];
        var fBtns = filterWrap ? filterWrap.querySelectorAll('button.menu_style') : [];
        for (var i = 0; i < fBtns.length; i++) {
            var txt = (fBtns[i].textContent || '').replace(/\\s+/g, '').trim();
            if (!txt) continue;
            filters.push({
                id: i,
                title: txt,
                isSelected: fBtns[i].classList.contains('select')
            });
        }
        var books = [];
        for (var j = 0; j < cards.length; j++) {
            var card = cards[j];
            var titleEl = card.querySelector('.book_foot .tag_1') || card.querySelector('.book_foot');
            var title = titleEl ? (titleEl.textContent || '').replace(/\\s+/g, ' ').trim() : '';
            var imgEl = card.querySelector('.book_img img') || card.querySelector('img');
            var imgURL = imgEl ? (imgEl.currentSrc || imgEl.src || imgEl.getAttribute('data-src') || '') : '';
            if (!title && !imgURL) continue;
            books.push({
                id: j,
                title: title || '教材',
                imageURL: imgURL
            });
        }
        var footers = [];
        var footBtns = document.querySelectorAll('#footer .footer_btn');
        for (var k = 0; k < footBtns.length; k++) {
            var ft = (footBtns[k].textContent || '').replace(/\\s+/g, '').trim();
            if (!ft) continue;
            footers.push({ id: k, title: ft });
        }
        var hasSort = !!document.getElementById('sort_btn');
        var hasAddShelf = !!document.querySelector('.mb_add_icon');
        return JSON.stringify({
            isBookshelf: true,
            filters: filters,
            books: books,
            footers: footers,
            hasSort: hasSort,
            hasAddShelf: hasAddShelf
        });
    })()
    """

    static let domDiagnostics = #"""
    (function() {
        function describe(el) {
            var s = el.tagName.toLowerCase();
            if (el.id) { s += '#' + el.id; }
            var cls = '';
            if (typeof el.className === 'string') { cls = el.className; }
            cls = cls.replace(/\s+/g, ' ').trim();
            if (cls) { s += '.' + cls.split(' ').join('.'); }
            return s;
        }
        var out = [];
        out.push('URL: ' + location.href);
        out.push('TITLE: ' + document.title);
        out.push('READY: ' + document.readyState);
        out.push('VIEWPORT: ' + window.innerWidth + 'x' + window.innerHeight + ' DPR=' + window.devicePixelRatio);
        if (document.body) { out.push('BODY: ' + describe(document.body)); }
        var selectors = 'header, nav, aside, footer, main, section, article, button, a, input, iframe, video, canvas, img, svg, div, span, p, h1, h2, h3';
        var els = document.querySelectorAll(selectors);
        var limit = 160;
        var shown = 0;
        for (var i = 0; i < els.length && shown < limit; i++) {
            var el = els[i];
            var rect = el.getBoundingClientRect();
            if (rect.width < 20 || rect.height < 12) { continue; }
            if (rect.bottom < -2000 || rect.top > window.innerHeight + 4000) { continue; }
            var style = window.getComputedStyle(el);
            if (style.display === 'none' || style.visibility === 'hidden' || parseFloat(style.opacity) === 0) { continue; }
            var text = (el.innerText || el.getAttribute('aria-label') || el.getAttribute('alt') || el.getAttribute('title') || '').replace(/\s+/g, ' ').trim();
            if (text.length > 36) { text = text.slice(0, 36) + '…'; }
            var extra = '';
            if (style.position !== 'static') { extra += ' ' + style.position; }
            if (style.zIndex && style.zIndex !== 'auto') { extra += ' z=' + style.zIndex; }
            if (style.backgroundColor && style.backgroundColor !== 'rgba(0, 0, 0, 0)') { extra += ' bg=' + style.backgroundColor; }
            out.push('[' + Math.round(rect.left) + ',' + Math.round(rect.top) + ' ' + Math.round(rect.width) + 'x' + Math.round(rect.height) + extra + '] ' + describe(el) + (text ? ' :: "' + text + '"' : ''));
            shown++;
        }
        out.push('--- matched ' + els.length + ' elements, showing ' + shown + ' ---');
        return out.join('\n');
    })()
    """#
}

// MARK: - スライド教材コンテンツリンク

struct SlideContentLink: Identifiable, Equatable {
    let id = UUID()
    let idx: Int
    let title: String
    let url: String
}

// MARK: - 目次エントリ

struct TOCEntry: Identifiable, Equatable {
    let id = UUID()
    let kind: String      // "chapter" | "section" | "item"
    let title: String
    let page: String
    let tag: String       // "h4" | "subli" | ""
    let idx: Int
}

// MARK: - 問題番号検索ヒット

struct ProblemSearchHit: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let pageNum: Int
    let pageLabel: String
    let slideURL: String
    let snippet: String
}

// MARK: - セッション Cookie 永続化（期限なしセッション Cookie を明示的に保存・復元）

private enum StudyCookieVault {
    private static let storageKey = "\(AppConfig.storageKeyPrefix).savedCookies.v1"

    private static func isTargetDomain(_ domain: String) -> Bool {
        let d = domain.lowercased()
        return AppConfig.cookieDomains.contains { !$0.isEmpty && d.contains($0.lowercased()) }
    }

    static func save(from store: WKHTTPCookieStore) {
        store.getAllCookies { cookies in
            let now = Date()
            var items: [[String: Any]] = []
            for cookie in cookies where isTargetDomain(cookie.domain) {
                if let exp = cookie.expiresDate, exp < now { continue }
                var dict: [String: Any] = [
                    "name": cookie.name,
                    "value": cookie.value,
                    "domain": cookie.domain,
                    "path": cookie.path,
                    "secure": cookie.isSecure,
                    "httpOnly": cookie.isHTTPOnly
                ]
                if let exp = cookie.expiresDate {
                    dict["expires"] = exp.timeIntervalSince1970
                }
                if let sameSite = cookie.sameSitePolicy?.rawValue {
                    dict["sameSite"] = sameSite
                }
                items.append(dict)
            }
            UserDefaults.standard.set(items, forKey: storageKey)
        }
    }

    static func restore(into store: WKHTTPCookieStore, completion: @escaping () -> Void) {
        guard let items = UserDefaults.standard.array(forKey: storageKey) as? [[String: Any]], !items.isEmpty else {
            completion()
            return
        }
        let now = Date()
        let fallbackExpiry = now.addingTimeInterval(60 * 60 * 24 * 30)
        let group = DispatchGroup()
        for item in items {
            guard let name = item["name"] as? String,
                  let value = item["value"] as? String,
                  let domain = item["domain"] as? String,
                  let path = item["path"] as? String else { continue }
            var props: [HTTPCookiePropertyKey: Any] = [
                .name: name,
                .value: value,
                .domain: domain,
                .path: path
            ]
            if let expTs = item["expires"] as? TimeInterval {
                let exp = Date(timeIntervalSince1970: expTs)
                if exp < now { continue }
                props[.expires] = exp
            } else {
                // 期限なしセッション Cookie は 30 日期限を付けて WKWebView 再起動後も残す
                props[.expires] = fallbackExpiry
            }
            if (item["secure"] as? Bool) == true {
                props[.secure] = "TRUE"
            }
            if let rawSameSite = item["sameSite"] as? String {
                props[.sameSitePolicy] = rawSameSite
            }
            if let cookie = HTTPCookie(properties: props) {
                group.enter()
                store.setCookie(cookie) {
                    group.leave()
                }
            }
        }
        group.notify(queue: .main) {
            completion()
        }
    }
}

// MARK: - 最終学習ページ永続化（再起動時に元々やっていた問題・ページをそのまま開く）

private enum StudySessionStore {
    private static let lastURLKey = "\(AppConfig.storageKeyPrefix).lastStudyURL.v1"

    static func isResumableStudyURL(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString),
              let host = url.host?.lowercased(),
              AppConfig.sessionHostKeywords.contains(where: { !$0.isEmpty && host.contains($0.lowercased()) }) else { return false }
        let path = url.path.lowercased()
        return AppConfig.studyPagePathKeywords.contains { !$0.isEmpty && path.contains($0.lowercased()) }
    }

    static func isSlideURL(_ url: URL) -> Bool {
        let path = url.path.lowercased()
        if !AppConfig.slideViewerPath.isEmpty && path.hasSuffix(AppConfig.slideViewerPath.lowercased()) {
            return true
        }
        return path.contains("slide")
    }

    static func numericSlidePageFragment(_ url: URL) -> Int? {
        guard isSlideURL(url),
              let frag = URLComponents(url: url, resolvingAgainstBaseURL: false)?.fragment,
              let val = frag.components(separatedBy: "&").first(where: { $0.hasPrefix("page=") }).map({ String($0.dropFirst(5)) }),
              !val.isEmpty,
              val.allSatisfy({ $0.isASCII && $0.isNumber }),
              let n = Int(val), n > 0 else { return nil }
        return n
    }

    static func saveLastStudyURL(_ urlString: String) {
        guard isResumableStudyURL(urlString), let url = URL(string: urlString) else { return }
        // スライド画面の #page=<数値> は無効な小問IDで再起動時に空白化するため保存しない
        if let printPage = numericSlidePageFragment(url) {
            if let paperURL = StudyCodeEngine.buildDirectPaperURL(printPage: printPage, currentURL: urlString) {
                UserDefaults.standard.set(paperURL.absoluteString, forKey: lastURLKey)
            }
            return
        }
        UserDefaults.standard.set(urlString, forKey: lastURLKey)
    }

    static func loadLastStudyTarget() -> (url: URL, pendingPrintPage: Int?)? {
        guard let raw = UserDefaults.standard.string(forKey: lastURLKey),
              isResumableStudyURL(raw),
              let url = URL(string: raw) else { return nil }
        if let printPage = numericSlidePageFragment(url) {
            if let paperURL = StudyCodeEngine.buildDirectPaperURL(printPage: printPage, currentURL: raw) {
                UserDefaults.standard.set(paperURL.absoluteString, forKey: lastURLKey)
                return (paperURL, printPage)
            }
            UserDefaults.standard.removeObject(forKey: lastURLKey)
            return nil
        }
        return (url, nil)
    }

    static func loadLastStudyURL() -> URL? {
        return loadLastStudyTarget()?.url
    }
}

// MARK: - 問題コード自動学習 & 直リンク生成（JSON 検索 0 件時・高速ジャンプ用の任意フォールバック）

enum StudyCodeEngine {
    private static let learnedPrefixesKey = "\(AppConfig.storageKeyPrefix).learnedPrefixes.v1"
    private static let learnedSubsKey = "\(AppConfig.storageKeyPrefix).learnedSubs.v1"
    private static let lastBookIDKey = "\(AppConfig.storageKeyPrefix).lastBookID.v1"
    private static let codeRegex = try? NSRegularExpression(pattern: "^(.*?)([A-Za-z])(\\d{3})$")
    private static let queryRegex = try? NSRegularExpression(pattern: "^([^0-9]+?)\\s*(\\d+)$")

    static func learn(from urlString: String) {
        guard let url = URL(string: urlString),
              let host = url.host?.lowercased(),
              AppConfig.sessionHostKeywords.contains(where: { !$0.isEmpty && host.contains($0.lowercased()) }),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }

        let bookID = components.queryItems?.first(where: { $0.name == "id" })?.value ?? ""
        guard !bookID.isEmpty else { return }
        let sub = components.queryItems?.first(where: { $0.name == "sub" })?.value ?? ""

        UserDefaults.standard.set(bookID, forKey: lastBookIDKey)
        if !sub.isEmpty {
            var subs = (UserDefaults.standard.dictionary(forKey: learnedSubsKey) as? [String: String]) ?? [:]
            if subs[bookID] != sub {
                subs[bookID] = sub
                UserDefaults.standard.set(subs, forKey: learnedSubsKey)
            }
        }

        guard !AppConfig.slideViewerPath.isEmpty,
              url.path.hasSuffix(AppConfig.slideViewerPath),
              let frag = components.fragment else { return }
        let pageVal = frag.components(separatedBy: "&")
            .first(where: { $0.hasPrefix("page=") })
            .map { String($0.dropFirst(5)) } ?? ""
        guard let codeRegex = codeRegex else { return }
        let ns = pageVal as NSString
        guard let m = codeRegex.firstMatch(in: pageVal, range: NSRange(location: 0, length: ns.length)) else { return }
        let prefix = ns.substring(with: m.range(at: 1))
        guard !prefix.isEmpty else { return }

        var prefixes = (UserDefaults.standard.dictionary(forKey: learnedPrefixesKey) as? [String: String]) ?? [:]
        if prefixes[bookID] != prefix {
            prefixes[bookID] = prefix
            UserDefaults.standard.set(prefixes, forKey: learnedPrefixesKey)
        }
    }

    static func buildDirectHit(for rawQuery: String, currentURL: String) -> ProblemSearchHit? {
        guard !AppConfig.slideViewerPath.isEmpty else { return nil }
        guard let baseURL = URL(string: currentURL),
              let scheme = baseURL.scheme,
              let host = baseURL.host else { return nil }
        let origin = "\(scheme)://\(host)"

        let components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        let activeBookID = components?.queryItems?.first(where: { $0.name == "id" })?.value
        let fallbackBookID = UserDefaults.standard.string(forKey: lastBookIDKey)
        guard let bookID = (activeBookID?.isEmpty == false ? activeBookID : fallbackBookID), !bookID.isEmpty else { return nil }

        let learnedSubs = (UserDefaults.standard.dictionary(forKey: learnedSubsKey) as? [String: String]) ?? [:]
        let activeSub = components?.queryItems?.first(where: { $0.name == "sub" })?.value
        let sub = (activeSub?.isEmpty == false ? activeSub : learnedSubs[bookID]) ?? ""
        guard !sub.isEmpty else { return nil }

        let learnedPrefixes = (UserDefaults.standard.dictionary(forKey: learnedPrefixesKey) as? [String: String]) ?? [:]
        guard let prefix = learnedPrefixes[bookID] ?? ProblemCodeConfig.seedPrefixes[bookID], !prefix.isEmpty else { return nil }

        let compact = rawQuery
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "　", with: "")
        guard let queryRegex = queryRegex else { return nil }
        let ns = compact as NSString
        guard let m = queryRegex.firstMatch(in: compact, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let kind = ns.substring(with: m.range(at: 1))
        guard let num = Int(ns.substring(with: m.range(at: 2))), num > 0, num < 1000 else { return nil }

        guard let typeMap = ProblemCodeConfig.typeLetterMaps.first(where: { bookID.contains($0.key) })?.value,
              let letter = typeMap[kind], !letter.isEmpty else { return nil }

        let code = String(format: "%@%@%03d", prefix, letter, num)
        var target = URLComponents(string: origin + AppConfig.slideViewerPath)
        target?.queryItems = [
            URLQueryItem(name: "id", value: bookID),
            URLQueryItem(name: "sub", value: sub)
        ]
        target?.fragment = "page=\(code)"
        guard let urlStr = target?.url?.absoluteString else { return nil }

        return ProblemSearchHit(
            title: "\(kind)\(num)",
            pageNum: 0,
            pageLabel: "直リンク",
            slideURL: urlStr,
            snippet: "コード \(code)（URL直ジャンプ）"
        )
    }

    static func savedBookContext(from urlStr: String?) -> (bookID: String, sub: String) {
        let learnedSubs = (UserDefaults.standard.dictionary(forKey: learnedSubsKey) as? [String: String]) ?? [:]
        var bookID = ""
        var sub = ""
        if let raw = urlStr, let u = URL(string: raw),
           let comps = URLComponents(url: u, resolvingAgainstBaseURL: false) {
            bookID = comps.queryItems?.first(where: { $0.name == "id" })?.value ?? ""
            sub = comps.queryItems?.first(where: { $0.name == "sub" })?.value ?? ""
        }
        if bookID.isEmpty {
            bookID = UserDefaults.standard.string(forKey: lastBookIDKey) ?? ""
        }
        if sub.isEmpty, !bookID.isEmpty {
            sub = learnedSubs[bookID] ?? ""
        }
        return (bookID, sub)
    }

    /// 紙面ビューアの直リンク URL を生成する。
    /// 紙面ビューアのハッシュは `#page=<整数>` 形式（見開き番号）。
    static func buildDirectPaperURL(printPage: Int, currentURL: String) -> URL? {
        guard !ProblemCodeConfig.paperViewerPath.isEmpty, printPage > 0,
              let baseURL = URL(string: currentURL),
              let scheme = baseURL.scheme,
              let host = baseURL.host else { return nil }
        let components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        let activeBookID = components?.queryItems?.first(where: { $0.name == "id" })?.value
        let fallbackBookID = UserDefaults.standard.string(forKey: lastBookIDKey)
        guard let bookID = (activeBookID?.isEmpty == false ? activeBookID : fallbackBookID), !bookID.isEmpty else { return nil }
        let learnedSubs = (UserDefaults.standard.dictionary(forKey: learnedSubsKey) as? [String: String]) ?? [:]
        let activeSub = components?.queryItems?.first(where: { $0.name == "sub" })?.value
        let sub = (activeSub?.isEmpty == false ? activeSub : learnedSubs[bookID]) ?? ""
        guard !sub.isEmpty else { return nil }

        // 紙面ビューアの URL フラグメントは見開き番号（印刷ページのおよそ半分）のため、
        // 初期着地は安全な整数にし、読み込み完了後のページジャンプで正確な印刷ページへ合わせる。
        let spreadGuess = max(1, (printPage + 1) / 2)
        var target = URLComponents(string: "\(scheme)://\(host)\(ProblemCodeConfig.paperViewerPath)")
        target?.queryItems = [
            URLQueryItem(name: "id", value: bookID),
            URLQueryItem(name: "sub", value: sub)
        ]
        target?.fragment = "page=\(spreadGuess)"
        return target?.url
    }
}

// MARK: - ネイティブ本棚モデル

struct BookshelfBookItem: Identifiable, Equatable {
    let id: Int
    let title: String
    let imageURL: String
}

struct BookshelfFilterItem: Identifiable, Equatable {
    let id: Int
    let title: String
    let isSelected: Bool
}

struct BookshelfFooterItem: Identifiable, Equatable {
    let id: Int
    let title: String
}

// MARK: - WebViewModel

final class WebViewModel: ObservableObject {
    static let homeURLString = AppConfig.homeURLString

    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var currentURLString = WebViewModel.homeURLString
    @Published var pageTitle = ""
    @Published var lastErrorMessage: String?
    @Published var isBookViewer = false
    @Published var isSlideViewer = false
    @Published var isBookshelfPage = false
    @Published var currentSlideTextbookPage: Int = 0
    private var lastResolvedSlideURL: String = ""
    private var jumpRequestToken: Int = 0
    @Published var showWebBookshelfFallback = false
    @Published var bookshelfBooks: [BookshelfBookItem] = []
    @Published var bookshelfFilters: [BookshelfFilterItem] = []
    @Published var bookshelfFooterItems: [BookshelfFooterItem] = []
    @Published var bookshelfCoverImages: [String: UIImage] = [:]
    @Published var bookshelfHasSort = false
    @Published var bookshelfHasAddShelf = false
    private var bookshelfRefreshGeneration: Int = 0
    @Published var activeSlideTab: String? = nil
    @Published var availableSlideTabs: Set<String> = []
    @Published var nativeAnswerImage: UIImage? = nil
    @Published var nativeAnswerError: String? = nil
    @Published var isLoadingAnswer: Bool = false
    @Published var slideTimerText: String = ""
    @Published var isSlideTimerPaused: Bool = false
    @Published var hasSlideContents: Bool = false
    @Published var slideContentsLinks: [SlideContentLink] = []
    @Published var showSlideContentsMenu: Bool = false
    @Published var isLoadingSlideContents: Bool = false
    @Published var slideContentsError: String? = nil
    @Published var tocEntries: [TOCEntry] = []
    @Published var showTOCSheet: Bool = false
    @Published var searchHits: [ProblemSearchHit] = []
    @Published var searchStatusMessage: String? = nil
    @Published var isSearchingProblem: Bool = false

    private var answerImageCache: [String: UIImage] = [:]
    private var lastSlideURLForCache: String = ""

    weak var webView: WKWebView?
    weak var activeWebView: WKWebView?
    @Published var hasPopup = false
    var onClosePopup: (() -> Void)?
    private var statusTimer: Timer?

    private var currentView: WKWebView? {
        activeWebView ?? webView
    }

    func startSlideStatusPolling() {
        stopSlideStatusPolling()
        refreshSlideStatus()
        statusTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.refreshSlideStatus()
        }
    }

    func stopSlideStatusPolling() {
        statusTimer?.invalidate()
        statusTimer = nil
    }

    func refreshSlideStatus() {
        guard isSlideViewer, let webView = currentView else { return }
        if let urlStr = webView.url?.absoluteString {
            StudySessionStore.saveLastStudyURL(urlStr)
            if urlStr != lastResolvedSlideURL {
                resolveCurrentSlideTextbookPage()
            }
        }
        webView.evaluateJavaScript(WebScripts.readSlideStatus) { [weak self] result, _ in
            guard let self = self,
                  let json = result as? String,
                  let data = json.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            DispatchQueue.main.async {
                if let t = obj["timerText"] as? String, self.slideTimerText != t {
                    self.slideTimerText = t
                }
                if let p = obj["isPaused"] as? Bool, self.isSlideTimerPaused != p {
                    self.isSlideTimerPaused = p
                }
                if let c = obj["hasContents"] as? Bool, self.hasSlideContents != c {
                    self.hasSlideContents = c
                }
                if let tabs = obj["availableTabs"] as? [String] {
                    let nextSet = Set(tabs)
                    if self.availableSlideTabs != nextSet {
                        self.availableSlideTabs = nextSet
                    }
                }
            }
        }
    }

    func toggleSlideTimer() {
        currentView?.evaluateJavaScript(WebScripts.toggleSlideTimer) { [weak self] _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self?.refreshSlideStatus()
            }
        }
    }

    func clickSlideContents() {
        openSlideContentsMenu()
    }

    func openSlideContentsMenu() {
        guard let webView = currentView else { return }
        slideContentsError = nil
        isLoadingSlideContents = true
        showSlideContentsMenu = true
        webView.callAsyncJavaScript(
            WebScripts.readSlideContentsJS,
            arguments: [:],
            in: nil,
            in: .page
        ) { [weak self] result in
            guard let self = self else { return }
            DispatchQueue.main.async {
                self.isLoadingSlideContents = false
                switch result {
                case .success(let value):
                    guard let dict = value as? [String: Any] else {
                        self.slideContentsError = "一覧を読み取れませんでした"
                        return
                    }
                    if let err = dict["error"] as? String {
                        self.slideContentsError = err
                        self.slideContentsLinks = []
                        return
                    }
                    let raw = (dict["items"] as? [[String: Any]]) ?? []
                    let parsed: [SlideContentLink] = raw.compactMap { d in
                        guard let title = d["title"] as? String, !title.isEmpty else { return nil }
                        let idx = (d["idx"] as? Int) ?? 0
                        let url = (d["url"] as? String) ?? ""
                        return SlideContentLink(idx: idx, title: title, url: url)
                    }
                    self.slideContentsLinks = parsed
                    if parsed.isEmpty {
                        self.slideContentsError = "項目がありません"
                    }
                case .failure(let error):
                    self.slideContentsError = error.localizedDescription
                }
            }
        }
    }

    func selectSlideContentLink(_ item: SlideContentLink) {
        showSlideContentsMenu = false
        guard let webView = currentView else { return }
        if !item.url.isEmpty {
            let absURL: String
            if let base = webView.url, let resolved = URL(string: item.url, relativeTo: base)?.absoluteURL {
                absURL = resolved.absoluteString
            } else {
                absURL = item.url
            }
            let escaped = absURL
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "'", with: "\\'")
            webView.evaluateJavaScript("window.open('\(escaped)', '_blank');", completionHandler: nil)
            return
        }
        webView.callAsyncJavaScript(
            WebScripts.clickSlideContentItemJS,
            arguments: ["targetIdx": item.idx],
            in: nil,
            in: .page,
            completionHandler: nil
        )
    }

    @Published var isLoadingTOC = false
    private var tocLoadToken = 0
    private var pendingTOCLoadAfterMainFinish = false

    func openTableOfContents() {
        tocLoadToken &+= 1
        let token = tocLoadToken
        pendingTOCLoadAfterMainFinish = false
        showTOCSheet = true

        if tocEntries.isEmpty {
            isLoadingTOC = true
        }

        // メイン WebView がすでに紙面ビューアなら、まず高速な DOM 読み取りを試す。
        // 取れない場合やスライドビューア表示中は、裏画面をリロードせず目次 JSON を直接取得する。
        if let main = webView, isPaperViewerURL(main.url?.absoluteString ?? "") {
            pollReadTOCEntries(token: token, attemptsLeft: 3)
        } else {
            fetchTOCEntriesFromJSON(token: token)
        }
    }

    private func tocIndexJSONPaths() -> [String] {
        var paths: [String] = []
        for t in AppConfig.textSearchJSONPaths {
            let replaced = t.replacingOccurrences(of: "search.json", with: "index.json")
            if replaced != t, !paths.contains(replaced) {
                paths.append(replaced)
            }
        }
        return paths
    }

    private func fetchTOCEntriesFromJSON(token: Int) {
        guard tocLoadToken == token else { return }
        guard let targetView = currentView ?? webView else {
            isLoadingTOC = false
            return
        }
        let ctx = StudyCodeEngine.savedBookContext(from: currentView?.url?.absoluteString ?? webView?.url?.absoluteString)
        let paths = tocIndexJSONPaths()
        guard !paths.isEmpty else {
            isLoadingTOC = false
            return
        }
        targetView.callAsyncJavaScript(
            WebScripts.fetchTOCJSONJS,
            arguments: [
                "fallbackBookID": ctx.bookID,
                "fallbackSub": ctx.sub,
                "indexPaths": paths
            ],
            in: nil,
            in: .page
        ) { [weak self] result in
            guard let self = self else { return }
            DispatchQueue.main.async {
                guard self.tocLoadToken == token else { return }
                var parsed: [TOCEntry] = []
                if case .success(let value) = result, let arr = value as? [[String: Any]] {
                    parsed = arr.compactMap { dict in
                        guard let kind = dict["kind"] as? String,
                              let title = dict["title"] as? String else { return nil }
                        let page = dict["page"] as? String ?? ""
                        let tag = dict["tag"] as? String ?? ""
                        let idx = (dict["idx"] as? Int) ?? (dict["idx"] as? NSNumber)?.intValue ?? -1
                        return TOCEntry(kind: kind, title: title, page: page, tag: tag, idx: idx)
                    }
                }
                self.tocEntries = parsed
                self.isLoadingTOC = false
            }
        }
    }

    private func pollReadTOCEntries(token: Int, attemptsLeft: Int) {
        guard tocLoadToken == token else { return }
        guard let main = webView ?? currentView else {
            isLoadingTOC = false
            return
        }
        main.evaluateJavaScript(WebScripts.readTOCEntries) { [weak self] result, _ in
            guard let self = self, self.tocLoadToken == token else { return }
            let parsed: [TOCEntry]
            if let json = result as? String,
               let data = json.data(using: .utf8),
               let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                parsed = arr.compactMap { dict in
                    guard let kind = dict["kind"] as? String,
                          let title = dict["title"] as? String else { return nil }
                    let page = dict["page"] as? String ?? ""
                    let tag = dict["tag"] as? String ?? ""
                    let idx = dict["idx"] as? Int ?? -1
                    return TOCEntry(kind: kind, title: title, page: page, tag: tag, idx: idx)
                }
            } else {
                parsed = []
            }
            if !parsed.isEmpty {
                DispatchQueue.main.async {
                    guard self.tocLoadToken == token else { return }
                    self.tocEntries = parsed
                    self.isLoadingTOC = false
                }
                return
            }
            let curStr = main.url?.absoluteString ?? ""
            if attemptsLeft > 0 && (self.isPaperViewerURL(curStr) || self.isLoading) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                    self?.pollReadTOCEntries(token: token, attemptsLeft: attemptsLeft - 1)
                }
                return
            }
            // DOM に目次が無い／初期化待ちの場合は JSON 直接取得へフォールバックする
            DispatchQueue.main.async {
                self.fetchTOCEntriesFromJSON(token: token)
            }
        }
    }

    func selectTOCEntry(_ entry: TOCEntry) {
        guard entry.idx >= 0, !entry.tag.isEmpty else { return }
        showTOCSheet = false
        if entry.tag == "jump" {
            if entry.idx > 0 {
                jumpToPageNumber(entry.idx)
            }
            return
        }
        let js = WebScripts.clickTOCEntry(tag: entry.tag, idx: entry.idx)
        webView?.evaluateJavaScript(js) { [weak self] _, _ in
            DispatchQueue.main.async {
                if self?.hasPopup == true {
                    self?.closePopup()
                }
            }
        }
    }

    private var searchRequestToken = 0

    func searchProblemNumber(_ rawQuery: String, completion: (([ProblemSearchHit], String?) -> Void)? = nil) {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            searchHits = []
            let msg = "番号を入力してください"
            searchStatusMessage = msg
            completion?([], msg)
            return
        }
        guard let main = webView ?? currentView else {
            completion?([], "教材画面を読み込み中です")
            return
        }
        searchRequestToken &+= 1
        let requestToken = searchRequestToken
        isSearchingProblem = true
        searchStatusMessage = nil
        searchHits = []

        main.callAsyncJavaScript(
            WebScripts.searchProblemJSONJS,
            arguments: [
                "rawQuery": query,
                "structuredPaths": AppConfig.structuredSearchJSONPaths,
                "textPaths": AppConfig.textSearchJSONPaths,
                "slideViewerPath": AppConfig.slideViewerPath
            ],
            in: nil,
            in: .page
        ) { [weak self] result in
            guard let self = self else { return }
            DispatchQueue.main.async {
                // 新しい検索が既に走っている場合は古い結果を反映しない
                guard self.searchRequestToken == requestToken else { return }
                self.isSearchingProblem = false
                switch result {
                case .success(let value):
                    guard let obj = value as? [String: Any] else {
                        let msg = "検索結果を読み取れませんでした"
                        self.searchStatusMessage = msg
                        completion?([], msg)
                        return
                    }
                    if let err = obj["error"] as? String {
                        self.searchStatusMessage = err
                        completion?([], err)
                        return
                    }
                    let rawHits = (obj["hits"] as? [[String: Any]]) ?? []
                    let parsed: [ProblemSearchHit] = rawHits.compactMap { d in
                        let title = (d["title"] as? String) ?? ""
                        let pageNum = (d["pageNum"] as? Int) ?? 0
                        let label = (d["pageLabel"] as? String) ?? (pageNum > 0 ? "P\(pageNum)" : "小問")
                        let slideURL = (d["slideURL"] as? String) ?? ""
                        let snippet = (d["snippet"] as? String) ?? ""
                        guard !title.isEmpty || pageNum > 0 || !slideURL.isEmpty else { return nil }
                        return ProblemSearchHit(
                            title: title.isEmpty ? label : title,
                            pageNum: pageNum,
                            pageLabel: label,
                            slideURL: slideURL,
                            snippet: snippet
                        )
                    }
                    var finalHits = parsed
                    let totalFound = (obj["totalFound"] as? Int) ?? parsed.count
                    var statusMsg: String? = nil
                    if finalHits.isEmpty, let direct = StudyCodeEngine.buildDirectHit(for: query, currentURL: self.currentURLString) {
                        finalHits = [direct]
                        statusMsg = "JSON 未登録のため問題コード直リンク（\(direct.snippet)）を作成しました"
                    } else if finalHits.isEmpty {
                        statusMsg = "「\(query)」は見つかりませんでした（番号のみで試すか、例題/練習を変えてみてください）"
                    } else if totalFound > finalHits.count {
                        statusMsg = "全 \(totalFound) 件中、先頭 \(finalHits.count) 件を表示中（例題/練習などを付けると絞れます）"
                    }
                    self.searchHits = finalHits
                    self.searchStatusMessage = statusMsg
                    completion?(finalHits, statusMsg)
                case .failure(let error):
                    if let direct = StudyCodeEngine.buildDirectHit(for: query, currentURL: self.currentURLString) {
                        let msg = "JSON 検索に失敗したため問題コード直リンク（\(direct.snippet)）に切り替えました"
                        self.searchHits = [direct]
                        self.searchStatusMessage = msg
                        completion?([direct], msg)
                    } else {
                        let msg = "検索エラー: \(error.localizedDescription)"
                        self.searchStatusMessage = msg
                        completion?([], msg)
                    }
                }
            }
        }
    }

    func resolveCurrentSlideTextbookPage(completion: ((Int) -> Void)? = nil) {
        guard isSlideViewer, let view = currentView else {
            completion?(0)
            return
        }
        let urlStr = view.url?.absoluteString ?? ""
        lastResolvedSlideURL = urlStr
        let args: [String: Any] = [
            "structuredPaths": AppConfig.structuredSearchJSONPaths
        ]
        view.callAsyncJavaScript(
            WebScripts.resolveSlideTextbookPageJS,
            arguments: args,
            in: nil,
            in: .page
        ) { [weak self] result in
            let page: Int
            if case .success(let value) = result {
                if let n = value as? Int {
                    page = n
                } else if let n = value as? NSNumber {
                    page = n.intValue
                } else {
                    page = 0
                }
            } else {
                page = 0
            }
            DispatchQueue.main.async {
                guard let self = self else { return }
                if self.currentView?.url?.absoluteString == urlStr {
                    if self.currentSlideTextbookPage != page {
                        self.currentSlideTextbookPage = page
                    }
                }
                completion?(page)
            }
        }
    }

    func jumpToCurrentSlideTextbookPage() {
        if currentSlideTextbookPage > 0 {
            jumpToPageNumber(currentSlideTextbookPage)
            return
        }
        resolveCurrentSlideTextbookPage { [weak self] page in
            guard let self = self else { return }
            if page > 0 {
                self.jumpToPageNumber(page)
            } else if self.hasPopup {
                self.closePopup()
            }
        }
    }

    /// フラグメントを除いて同じ文書か（スキーム・ホスト・ポート・パス・クエリが一致するか）。
    private func isSameDocument(_ a: URL, _ b: URL) -> Bool {
        guard let ca = URLComponents(url: a, resolvingAgainstBaseURL: false),
              let cb = URLComponents(url: b, resolvingAgainstBaseURL: false) else { return false }
        let qa = (ca.queryItems ?? []).map { "\($0.name)=\($0.value ?? "")" }.sorted()
        let qb = (cb.queryItems ?? []).map { "\($0.name)=\($0.value ?? "")" }.sorted()
        return ca.scheme == cb.scheme && ca.host == cb.host && ca.port == cb.port
            && ca.path == cb.path && qa == qb
    }

    /// スライドビューアのローダー (#loader-bg) が消えないまま固まった場合の2段階リカバリ。
    /// 新しい遷移が始まるとトークンが進み、古いチェックは無効になる。
    private var slideLoaderWatchdogToken = 0
    private var slideNavigationToken = 0

    func cancelSlideLoaderWatchdog() {
        slideLoaderWatchdogToken &+= 1
    }

    func slideWebViewDidFinishLoading(_ webView: WKWebView) {
        guard webView === currentView,
              let url = webView.url,
              isSlideViewer || url.absoluteString.lowercased().contains("slide") else { return }
        // スライド URL に数値だけの #page=N が載っている場合は DB 不在で必ず空白化するため、
        // ローダー監視を待たず即座に紙面ビューアへ切り替えて該当ページへジャンプする。
        if let numericPage = StudySessionStore.numericSlidePageFragment(url),
           fallbackToPaperViewerIfPossible(from: url, pageNum: numericPage) {
            return
        }
        startSlideLoaderWatchdog(for: url, attempt: 0)
    }

    private func reopenSlideCleanly(url: URL, in view: WKWebView) {
        if hasPopup, view !== webView {
            slideNavigationToken &+= 1
            let navToken = slideNavigationToken
            closePopup()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                guard let self = self, self.slideNavigationToken == navToken else { return }
                let lit = WebScripts.jsStringLiteral(url.absoluteString)
                self.webView?.evaluateJavaScript("window.open(\(lit), '_blank');", completionHandler: nil)
                self.startSlideLoaderWatchdog(for: url, attempt: 1)
            }
        } else {
            // 同一 URL でも hash-only 移動に吸収されないよう origin から強制再読込する
            view.reloadFromOrigin()
            startSlideLoaderWatchdog(for: url, attempt: 1)
        }
    }

    private func extractFragmentPageValue(from url: URL) -> String {
        guard let frag = URLComponents(url: url, resolvingAgainstBaseURL: false)?.fragment else { return "" }
        return frag.components(separatedBy: "&")
            .first(where: { $0.hasPrefix("page=") })
            .map { String($0.dropFirst(5)) } ?? ""
    }

    private func fallbackToPaperViewerIfPossible(from slideURL: URL, pageNum: Int) -> Bool {
        let numericFragPage = StudySessionStore.numericSlidePageFragment(slideURL) ?? 0
        let targetPage = pageNum > 0 ? pageNum : (currentSlideTextbookPage > 0 ? currentSlideTextbookPage : numericFragPage)
        guard targetPage > 0 else { return false }
        cancelSlideLoaderWatchdog()
        lastErrorMessage = nil
        if hasPopup {
            if isMainWebViewOnSameBookPaperViewer() {
                jumpToPageNumber(targetPage)
                return true
            }
        }
        if let paperURL = StudyCodeEngine.buildDirectPaperURL(printPage: targetPage, currentURL: slideURL.absoluteString) {
            jumpRequestToken &+= 1
            let token = jumpRequestToken
            pendingPaperJumpPage = targetPage
            pendingPaperJumpToken = token
            if hasPopup {
                closePopup()
            }
            webView?.load(URLRequest(url: paperURL))
            return true
        }
        return false
    }

    private func startSlideLoaderWatchdog(for url: URL, attempt: Int = 0) {
        slideLoaderWatchdogToken &+= 1
        let token = slideLoaderWatchdogToken
        let delay: TimeInterval = (attempt == 0) ? 3.5 : 4.5
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self, self.slideLoaderWatchdogToken == token else { return }
            guard let view = self.currentView,
                  let cur = view.url,
                  self.isSameDocument(cur, url),
                  (cur.fragment ?? "") == (url.fragment ?? ""),
                  self.isSlideViewer || cur.absoluteString.lowercased().contains("slide") else { return }
            view.evaluateJavaScript(WebScripts.inspectSlideLoaderJS) { [weak self] result, _ in
                guard let self = self, self.slideLoaderWatchdogToken == token else { return }
                guard let json = result as? String,
                      let data = json.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
                let loaderVisible = (obj["loaderVisible"] as? Bool) ?? false
                let readyState = (obj["readyState"] as? String) ?? ""
                let hasContent = (obj["hasContent"] as? Bool) ?? false
                guard loaderVisible else { return }

                // 背後で描画が済んでいるなら、固まった黒カーテンを外すだけで復帰できる
                if hasContent {
                    view.evaluateJavaScript(WebScripts.forceHideSlideLoaderJS, completionHandler: nil)
                    return
                }

                // 1回目: pageId が問題 DB に無ければ即座に紙面ビューアへフォールバックする
                // （存在しない pageId はスライド初期化が必ず例外で停止するためリロードしても復旧しない）
                if attempt == 0 {
                    if readyState == "complete" {
                        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
                        let bookID = comps?.queryItems?.first(where: { $0.name == "id" })?.value ?? ""
                        let sub = comps?.queryItems?.first(where: { $0.name == "sub" })?.value ?? ""
                        let pid = self.extractFragmentPageValue(from: url)
                        if !bookID.isEmpty && !sub.isEmpty && !pid.isEmpty {
                            view.callAsyncJavaScript(
                                WebScripts.verifySlidePageIdJS,
                                arguments: [
                                    "bookID": bookID,
                                    "bookSub": sub,
                                    "pageID": pid,
                                    "structuredPaths": AppConfig.structuredSearchJSONPaths
                                ],
                                in: nil,
                                in: .page
                            ) { [weak self] vResult in
                                DispatchQueue.main.async {
                                    guard let self = self, self.slideLoaderWatchdogToken == token else { return }
                                    if case .success(let val) = vResult,
                                       let dict = val as? [String: Any],
                                       let hasDB = dict["hasQuesDB"] as? Bool, hasDB,
                                       let exists = dict["exists"] as? Bool, !exists {
                                        if self.fallbackToPaperViewerIfPossible(from: url, pageNum: self.currentSlideTextbookPage) {
                                            return
                                        }
                                        view.evaluateJavaScript(WebScripts.forceHideSlideLoaderJS, completionHandler: nil)
                                        self.lastErrorMessage = "この問題の小問スライドが見つかりませんでした。目次やページ番号から開いてください。"
                                        return
                                    }
                                    self.reopenSlideCleanly(url: url, in: view)
                                }
                            }
                            return
                        }
                        self.reopenSlideCleanly(url: url, in: view)
                    } else {
                        self.startSlideLoaderWatchdog(for: url, attempt: 1)
                    }
                    return
                }

                // 2回目でも解消しない場合は、紙面ページが分かれば紙面ビューアへ切り替える
                if self.fallbackToPaperViewerIfPossible(from: url, pageNum: self.currentSlideTextbookPage) {
                    return
                }
                view.evaluateJavaScript(WebScripts.forceHideSlideLoaderJS, completionHandler: nil)
                self.lastErrorMessage = "スライドの読み込みが完了しませんでした。目次やページ指定で紙面から開いてください。"
            }
        }
    }

    func selectSearchHit(_ hit: ProblemSearchHit, preferPaper: Bool = false) {
        selectSearchHit(hit, preferPaper: preferPaper, slidePageVerified: false)
    }

    private func selectSearchHit(_ hit: ProblemSearchHit, preferPaper: Bool, slidePageVerified: Bool) {
        if preferPaper, hit.pageNum > 0 {
            jumpToPageNumber(hit.pageNum)
            return
        }
        if !hit.slideURL.isEmpty, let url = URL(string: hit.slideURL) {
            let isSlideTarget = !AppConfig.slideViewerPath.isEmpty && url.path.hasSuffix(AppConfig.slideViewerPath)
            // 小問スライドを開く前に問題 DB で pageId の実在チェックを行い、
            // 存在しないコード／ページ番号による黒画面無限ロードを防ぐ。
            if isSlideTarget && !slidePageVerified, let checker = currentView ?? webView {
                let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
                let bookID = comps?.queryItems?.first(where: { $0.name == "id" })?.value ?? ""
                let sub = comps?.queryItems?.first(where: { $0.name == "sub" })?.value ?? ""
                let pid = extractFragmentPageValue(from: url)
                if !bookID.isEmpty && !sub.isEmpty && !pid.isEmpty {
                    slideNavigationToken &+= 1
                    let verifyToken = slideNavigationToken
                    checker.callAsyncJavaScript(
                        WebScripts.verifySlidePageIdJS,
                        arguments: [
                            "bookID": bookID,
                            "bookSub": sub,
                            "pageID": pid,
                            "structuredPaths": AppConfig.structuredSearchJSONPaths
                        ],
                        in: nil,
                        in: .page
                    ) { [weak self] result in
                        DispatchQueue.main.async {
                            guard let self = self, self.slideNavigationToken == verifyToken else { return }
                            if case .success(let val) = result, let dict = val as? [String: Any] {
                                let hasDB = (dict["hasQuesDB"] as? Bool) ?? false
                                let exists = (dict["exists"] as? Bool) ?? true
                                let dbPage = (dict["pageNum"] as? Int) ?? (dict["pageNum"] as? NSNumber)?.intValue ?? 0
                                let resolvedPage = hit.pageNum > 0 ? hit.pageNum : dbPage
                                if hasDB && !exists {
                                    // 無効な小問 ID ならスライドを開かず紙面ビューアへ切り替える
                                    if !self.fallbackToPaperViewerIfPossible(from: url, pageNum: resolvedPage) {
                                        self.lastErrorMessage = "「\(hit.title)」の小問スライドが見つかりませんでした（ページ番号が未登録です）"
                                    }
                                    return
                                }
                                let canonical = (dict["canonicalPageId"] as? String) ?? pid
                                var updatedURL = hit.slideURL
                                if !canonical.isEmpty && canonical != pid,
                                   var uc = URLComponents(url: url, resolvingAgainstBaseURL: false) {
                                    uc.fragment = "page=\(canonical)"
                                    updatedURL = uc.url?.absoluteString ?? hit.slideURL
                                }
                                let adjusted = ProblemSearchHit(
                                    title: hit.title,
                                    pageNum: resolvedPage,
                                    pageLabel: resolvedPage > 0 ? "P\(resolvedPage)" : hit.pageLabel,
                                    slideURL: updatedURL,
                                    snippet: hit.snippet
                                )
                                self.selectSearchHit(adjusted, preferPaper: false, slidePageVerified: true)
                                return
                            }
                            self.selectSearchHit(hit, preferPaper: false, slidePageVerified: true)
                        }
                    }
                    return
                }
            }

            showTOCSheet = false
            closeSlideDrawer()
            lastErrorMessage = nil
            answerImageCache.removeAll()
            currentSlideTextbookPage = hit.pageNum
            lastResolvedSlideURL = hit.slideURL
            slideNavigationToken &+= 1
            let navToken = slideNavigationToken

            if hasPopup, let popup = currentView, popup !== webView {
                if let currentURL = popup.url,
                   isSameDocument(currentURL, url),
                   currentURL.fragment != url.fragment {
                    // 同じスライドビューアの別 #page へ移動する際、location.hash + reload() は
                    // 初期化競合で #loader-bg（黒画面 Loading...）が固まるため、
                    // 初回オープンと同じ経路（ポップアップを閉じて新規 window.open）でクリーンに開く。
                    closePopup()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                        guard let self = self, self.slideNavigationToken == navToken else { return }
                        let lit = WebScripts.jsStringLiteral(hit.slideURL)
                        self.webView?.evaluateJavaScript("window.open(\(lit), '_blank');", completionHandler: nil)
                        self.startSlideLoaderWatchdog(for: url, attempt: 0)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                            self?.refreshSlideStatus()
                        }
                    }
                    return
                } else {
                    popup.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
                }
            } else {
                let lit = WebScripts.jsStringLiteral(hit.slideURL)
                webView?.evaluateJavaScript("window.open(\(lit), '_blank');", completionHandler: nil)
            }
            startSlideLoaderWatchdog(for: url, attempt: 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.refreshSlideStatus()
            }
            return
        }
        if hit.pageNum > 0 {
            jumpToPageNumber(hit.pageNum)
        }
    }

    /// 保存済みのスライド URL / 教材ページ番号を使って即座に教材を開く
    func openLinkedTextbook(pageNum: Int?, slideURL: String?, title: String?) {
        if let s = slideURL, !s.isEmpty {
            let hit = ProblemSearchHit(
                title: title ?? "",
                pageNum: pageNum ?? 0,
                pageLabel: (pageNum ?? 0) > 0 ? "P\(pageNum!)" : "小問",
                slideURL: s,
                snippet: ""
            )
            selectSearchHit(hit, preferPaper: false)
            return
        }
        if let p = pageNum, p > 0 {
            jumpToPageNumber(p)
        }
    }

    /// 紙面ビューアの読み込み完了後に実行する保留中のページジャンプ。
    /// 「P234へ」やキーパッドで、メインが本棚など紙面ビューア以外だった場合に使う。
    private var pendingPaperJumpPage: Int?
    private var pendingPaperJumpToken = 0

    /// URL が紙面ビューアか判定する（小問スライドは studyPagePathKeywords にも含まれるため除外する）。
    private func isPaperViewerURL(_ urlStr: String) -> Bool {
        let lower = urlStr.lowercased()
        if lower.contains("slide") {
            return false
        }
        let paperPath = ProblemCodeConfig.paperViewerPath.lowercased()
        if !paperPath.isEmpty {
            return lower.contains(paperPath)
        }
        return AppConfig.studyPagePathKeywords.contains(where: { !$0.isEmpty && urlStr.contains($0) })
    }

    /// URL のフラグメントから印刷ページ番号（`#page=245` / `#page=page245` 等）を取り出す。
    private func extractHashPageNumber(from urlStr: String) -> Int? {
        guard let frag = URLComponents(string: urlStr)?.fragment,
              let regex = try? NSRegularExpression(pattern: #"page=(?:page)?(\d+)"#),
              let match = regex.firstMatch(in: frag, range: NSRange(frag.startIndex..., in: frag)),
              let range = Range(match.range(at: 1), in: frag),
              let num = Int(frag[range]),
              num > 0 else { return nil }
        return num
    }

    /// メイン WebView が、開いている小問スライドと同じ本の紙面ビューアを開いているか。
    /// ポップアップを閉じてそのままジャンプできるのはこの場合だけで、メインが本棚や
    /// 別本・小問スライドのときはポップアップを閉じてもジャンプ先がないため遷移させる。
    private func isMainWebViewOnSameBookPaperViewer() -> Bool {
        guard let mainURL = webView?.url else { return false }
        guard isPaperViewerURL(mainURL.absoluteString) else { return false }
        guard let popupURL = currentView?.url, popupURL != mainURL else { return true }
        let mainID = URLComponents(url: mainURL, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "id" })?.value ?? ""
        let popupID = URLComponents(url: popupURL, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "id" })?.value ?? ""
        if mainID.isEmpty || popupID.isEmpty { return true }
        return mainID == popupID
    }

    /// メイン WebView の読み込み完了時に呼ばれる。紙面ビューアへ遷移させるために
    /// 保留しておいたページジャンプがあれば、ビューアの初期化を待ってから実行する。
    /// 紙面ビューア以外に着地した場合は保留を破棄する。
    func mainWebViewDidFinishLoading() {
        if pendingTOCLoadAfterMainFinish {
            pendingTOCLoadAfterMainFinish = false
            let token = tocLoadToken
            if let urlStr = webView?.url?.absoluteString, isPaperViewerURL(urlStr) {
                pollReadTOCEntries(token: token, attemptsLeft: 12)
            } else {
                isLoadingTOC = false
            }
        }
        if let page = pendingPaperJumpPage {
            let token = pendingPaperJumpToken
            pendingPaperJumpPage = nil
            guard token == jumpRequestToken,
                  let urlStr = webView?.url?.absoluteString,
                  isPaperViewerURL(urlStr) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self = self, self.jumpRequestToken == token else { return }
                self.runPageJumpChain(page: page, token: token)
            }
            return
        }
        // 開き直し（再起動時の最終ページ復元など）で紙面ビューアが #page=N / #page=pageN 付きで
        // 読み込まれた場合、ビューアは見開きの左ページを表示したままになることがある。
        // ジャンプ時と同じ位置合わせ（横スクロールのみ、次ページクリックなし）を走らせる。
        guard let urlStr = webView?.url?.absoluteString,
              isPaperViewerURL(urlStr),
              let hashPage = extractHashPageNumber(from: urlStr) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self = self,
                  self.pendingPaperJumpPage == nil,
                  self.webView?.url?.absoluteString == urlStr else { return }
            self.webView?.evaluateJavaScript(
                WebScripts.verifyAndAlignPageJS(targetPage: hashPage, allowStepAdvance: false),
                completionHandler: nil
            )
        }
    }

    func jumpToPageNumber(_ page: Int) {
        guard page > 0 else { return }
        showTOCSheet = false
        jumpRequestToken &+= 1
        let token = jumpRequestToken
        if hasPopup {
            if isMainWebViewOnSameBookPaperViewer() {
                // 従来通り：ポップアップを閉じ、裏の紙面ビューアでジャンプする。
                closePopup()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                    self?.runPageJumpChain(page: page, token: token)
                }
                return
            }
            // メインが本棚など紙面ビューア以外（または別本）の場合：小問スライドの
            // 本の紙面 URL を組み立て、メインで読み込んでからジャンプする。
            // 従来はポップアップを閉じるだけで、ジャンプ先のない本棚が残っていた。
            if let popupURL = currentView?.url?.absoluteString,
               let paperURL = StudyCodeEngine.buildDirectPaperURL(printPage: page, currentURL: popupURL) {
                pendingPaperJumpPage = page
                pendingPaperJumpToken = token
                closePopup()
                webView?.load(URLRequest(url: paperURL))
                return
            }
            closePopup()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.runPageJumpChain(page: page, token: token)
            }
            return
        }
        // ポップアップなしでもメイン自体がスライドビューア（または非紙面）の場合は、
        // スライド上で #pageNumJump を探して location.reload() に落とすと黒画面で固まるため、
        // 先に紙面ビューア URL を組み立てて読み込んでからジャンプする。
        if let mainURLStr = webView?.url?.absoluteString,
           !isPaperViewerURL(mainURLStr),
           (isSlideViewer || mainURLStr.lowercased().contains("slide")),
           let paperURL = StudyCodeEngine.buildDirectPaperURL(printPage: page, currentURL: mainURLStr) {
            pendingPaperJumpPage = page
            pendingPaperJumpToken = token
            webView?.load(URLRequest(url: paperURL))
            return
        }
        runPageJumpChain(page: page, token: token)
    }

    func schedulePendingPaperJump(page: Int) {
        guard page > 0 else { return }
        jumpRequestToken &+= 1
        pendingPaperJumpPage = page
        pendingPaperJumpToken = jumpRequestToken
    }

    /// 紙面ビューア上でページジャンプ＋位置合わせを実行する（共通の実行チェーン）。
    private func runPageJumpChain(page: Int, token: Int) {
        guard jumpRequestToken == token else { return }
        webView?.evaluateJavaScript(WebScripts.jumpToPage(pageNumber: page)) { [weak self] res, _ in
            guard let self = self, self.jumpRequestToken == token else { return }
            if let s = res as? String, s == "is_slide",
               let cur = self.webView?.url,
               self.fallbackToPaperViewerIfPossible(from: cur, pageNum: page) {
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self = self, self.jumpRequestToken == token else { return }
                self.webView?.evaluateJavaScript(WebScripts.verifyAndAlignPageJS(targetPage: page, allowStepAdvance: true)) { [weak self] _, _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
                        guard let self = self, self.jumpRequestToken == token else { return }
                        self.webView?.evaluateJavaScript(WebScripts.verifyAndAlignPageJS(targetPage: page, allowStepAdvance: false)) { [weak self] _, _ in
                            guard let self = self, self.jumpRequestToken == token else { return }
                            // ページ先頭がアプリの上部バーに隠れないよう、上部バー分だけ
                            // 縦スクロールを上へずらす。横方向のページ合わせは触らない。
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                                guard let self = self, self.jumpRequestToken == token else { return }
                                let topInset = self.webView?.scrollView.contentInset.top ?? 0
                                self.webView?.evaluateJavaScript(
                                    WebScripts.ensurePageTopVisibleJS(topInset: topInset),
                                    completionHandler: nil
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    deinit {
        statusTimer?.invalidate()
    }

    func clickSlideTab(_ label: String) {
        // 同じタブを再タップしたらネイティブパネルを閉じる
        if activeSlideTab == label {
            closeSlideDrawer()
            return
        }
        guard let webView = currentView else { return }
        let cacheKey = "\(currentURLString)::\(label)"
        if lastSlideURLForCache != currentURLString {
            answerImageCache.removeAll()
            lastSlideURLForCache = currentURLString
        }
        activeSlideTab = label
        nativeAnswerError = nil

        if let cached = answerImageCache[cacheKey] {
            nativeAnswerImage = cached
            isLoadingAnswer = false
            return
        }

        nativeAnswerImage = nil
        isLoadingAnswer = true
        webView.callAsyncJavaScript(
            WebScripts.extractSlideTabImageJS,
            arguments: ["targetLabel": label],
            in: nil,
            in: .page
        ) { [weak self] result in
            guard let self = self else { return }
            DispatchQueue.main.async {
                guard self.activeSlideTab == label else { return }
                self.isLoadingAnswer = false
                switch result {
                case .success(let value):
                    guard let dict = value as? [String: Any] else {
                        self.nativeAnswerError = "画像を読み取れませんでした"
                        return
                    }
                    if let dataURL = dict["dataURL"] as? String,
                       let commaIdx = dataURL.firstIndex(of: ",") {
                        let base64 = String(dataURL[dataURL.index(after: commaIdx)...])
                        if let data = Data(base64Encoded: base64),
                           let image = UIImage(data: data) {
                            self.answerImageCache[cacheKey] = image
                            self.nativeAnswerImage = image
                            return
                        }
                    }
                    self.nativeAnswerError = (dict["error"] as? String) ?? "画像を取得できませんでした"
                case .failure(let error):
                    self.nativeAnswerError = error.localizedDescription
                }
            }
        }
    }

    func closeSlideDrawer() {
        activeSlideTab = nil
        nativeAnswerImage = nil
        nativeAnswerError = nil
        isLoadingAnswer = false
    }

    func slidePrev() {
        showSlideContentsMenu = false
        slideContentsLinks = []
        currentSlideTextbookPage = 0
        lastResolvedSlideURL = ""
        currentView?.evaluateJavaScript(WebScripts.clickSlideNav(isNext: false), completionHandler: nil)
        closeSlideDrawer()
        answerImageCache.removeAll()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.refreshSlideStatus()
        }
    }

    func slideNext() {
        showSlideContentsMenu = false
        slideContentsLinks = []
        currentSlideTextbookPage = 0
        lastResolvedSlideURL = ""
        currentView?.evaluateJavaScript(WebScripts.clickSlideNav(isNext: true), completionHandler: nil)
        closeSlideDrawer()
        answerImageCache.removeAll()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.refreshSlideStatus()
        }
    }

    func goBack() {
        currentView?.goBack()
        scheduleBookshelfRefresh()
    }

    func goForward() {
        currentView?.goForward()
        scheduleBookshelfRefresh()
    }

    func reload() {
        lastErrorMessage = nil
        if let view = currentView, let url = view.url,
           isSlideViewer || url.absoluteString.lowercased().contains("slide") {
            if let numericPage = StudySessionStore.numericSlidePageFragment(url),
               fallbackToPaperViewerIfPossible(from: url, pageNum: numericPage) {
                scheduleBookshelfRefresh()
                return
            }
            if hasPopup, view !== webView {
                reopenSlideCleanly(url: url, in: view)
            } else {
                view.reloadFromOrigin()
                startSlideLoaderWatchdog(for: url, attempt: 0)
            }
        } else {
            currentView?.reload()
        }
        scheduleBookshelfRefresh()
    }

    func stopLoading() {
        currentView?.stopLoading()
    }

    func closePopup() {
        onClosePopup?()
    }

    func openHome() {
        onClosePopup?()
        guard let url = URL(string: WebViewModel.homeURLString) else { return }
        webView?.load(URLRequest(url: url))
    }

    func goHome() {
        showWebBookshelfFallback = false
        openHome()
        scheduleBookshelfRefresh()
    }

    /// 現在の URL に教材ID（sub / id）が含まれているか
    var hasTextbookParams: Bool {
        let candidates = [currentView?.url?.absoluteString, webView?.url?.absoluteString, currentURLString]
        for case let raw? in candidates where !raw.isEmpty {
            if let comps = URLComponents(string: raw),
               let items = comps.queryItems {
                let sub = items.first(where: { $0.name == "sub" })?.value ?? ""
                let id = items.first(where: { $0.name == "id" })?.value ?? ""
                if !sub.isEmpty && !id.isEmpty {
                    return true
                }
            }
        }
        return false
    }

    func loadURLString(_ rawURL: String) {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed) else {
            goHome()
            return
        }
        onClosePopup?()
        showWebBookshelfFallback = false
        if currentURLString == trimmed {
            if isBookshelfURL(trimmed) {
                scheduleBookshelfRefresh()
            }
            // 記録上の URL と実際の WebView の URL が別文書のときだけ読み込み直す
            // （クエリ順やエンコード差での不要なフルリロードを防ぐ）。
            if let comps = URLComponents(string: trimmed),
               let items = comps.queryItems,
               !(items.first(where: { $0.name == "sub" })?.value ?? "").isEmpty,
               !(items.first(where: { $0.name == "id" })?.value ?? "").isEmpty,
               !hasPopup {
                let isSame = webView?.url.map { isSameDocument($0, url) && ($0.fragment ?? "") == (url.fragment ?? "") } ?? false
                if !isSame {
                    webView?.load(URLRequest(url: url))
                }
            }
            return
        }
        webView?.load(URLRequest(url: url))
        if isBookshelfURL(trimmed) {
            scheduleBookshelfRefresh()
        }
    }

    func isBookshelfURL(_ rawURL: String) -> Bool {
        rawURL.lowercased().contains("bookshelf") || rawURL == WebViewModel.homeURLString
    }

    func isLoginPageURL(_ rawURL: String) -> Bool {
        let lower = rawURL.lowercased()
        if AppConfig.loginPagePathKeywords.contains(where: { !$0.isEmpty && lower.contains($0.lowercased()) }) {
            return true
        }
        let patterns = ["/login", "/signin", "/sign_in", "/auth/", "/sso/", "/oauth", "/logout", "accounts.google.", "login.microsoftonline."]
        return patterns.contains(where: { lower.contains($0) })
    }

    func clearBookshelfOverlay() {
        bookshelfRefreshGeneration += 1
        if isBookshelfPage {
            isBookshelfPage = false
        }
        if showWebBookshelfFallback {
            showWebBookshelfFallback = false
        }
        if !bookshelfBooks.isEmpty {
            bookshelfBooks = []
        }
    }

    // MARK: ネイティブ本棚連携（認証済み DOM をそのまま SwiftUI 化）

    func scheduleBookshelfRefresh(allowClearIfEmpty: Bool = false) {
        bookshelfRefreshGeneration += 1
        let gen = bookshelfRefreshGeneration
        let delays: [TimeInterval] = [0.0, 0.25, 0.65, 1.25, 2.2]
        for (idx, delay) in delays.enumerated() {
            let isFinal = (idx == delays.count - 1)
            let work: () -> Void = { [weak self] in
                guard let self = self, self.bookshelfRefreshGeneration == gen else { return }
                if self.isSlideViewer || self.isBookViewer { return }
                self.refreshBookshelf(allowClearIfEmpty: allowClearIfEmpty && isFinal) { [weak self] foundBooks in
                    guard let self = self, self.bookshelfRefreshGeneration == gen else { return }
                    if foundBooks {
                        // 教材一覧が取得できたら以降の再試行を停止（不要な再評価を防止）
                        self.bookshelfRefreshGeneration += 1
                    }
                }
            }
            if delay == 0 {
                work()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            }
        }
    }

    func refreshBookshelf(allowClearIfEmpty: Bool = false, completion: ((Bool) -> Void)? = nil) {
        guard let view = currentView else {
            completion?(false)
            return
        }
        if let activeURL = view.url?.absoluteString, isLoginPageURL(activeURL) {
            DispatchQueue.main.async {
                self.clearBookshelfOverlay()
                completion?(false)
            }
            return
        }
        view.evaluateJavaScript(WebScripts.scrapeBookshelfJS) { [weak self] result, _ in
            guard let self = self, let jsonStr = result as? String,
                  let data = jsonStr.data(using: .utf8),
                  let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                DispatchQueue.main.async { completion?(false) }
                return
            }
            let isShelf = obj["isBookshelf"] as? Bool ?? false
            let forceClear = obj["forceClear"] as? Bool ?? false
            let rawBooks = obj["books"] as? [[String: Any]] ?? []
            DispatchQueue.main.async {
                if forceClear {
                    self.clearBookshelfOverlay()
                    completion?(false)
                    return
                }
                if !isShelf {
                    // 遷移途中のフレームや bfcache 復帰直後で一瞬 false になっても即座に一覧を消さない
                    if allowClearIfEmpty {
                        self.clearBookshelfOverlay()
                    }
                    completion?(false)
                    return
                }
                // カードが 0 件なら未ログインやモーダル表示中の可能性が高いため、勝手に本棚を被せない
                if rawBooks.isEmpty && !self.isBookshelfPage {
                    completion?(false)
                    return
                }
                if !self.isBookshelfPage {
                    self.isBookshelfPage = true
                }
                let rawFilters = obj["filters"] as? [[String: Any]] ?? []
                let parsedFilters: [BookshelfFilterItem] = rawFilters.compactMap { dict in
                    guard let id = dict["id"] as? Int, let title = dict["title"] as? String else { return nil }
                    return BookshelfFilterItem(id: id, title: title, isSelected: dict["isSelected"] as? Bool ?? false)
                }
                if !parsedFilters.isEmpty && self.bookshelfFilters != parsedFilters {
                    self.bookshelfFilters = parsedFilters
                }
                let parsedBooks: [BookshelfBookItem] = rawBooks.compactMap { dict in
                    guard let id = dict["id"] as? Int, let title = dict["title"] as? String else { return nil }
                    return BookshelfBookItem(id: id, title: title, imageURL: dict["imageURL"] as? String ?? "")
                }
                if !parsedBooks.isEmpty || allowClearIfEmpty {
                    if self.bookshelfBooks != parsedBooks {
                        self.bookshelfBooks = parsedBooks
                    }
                }
                let rawFooters = obj["footers"] as? [[String: Any]] ?? []
                let parsedFooters: [BookshelfFooterItem] = rawFooters.compactMap { dict in
                    guard let id = dict["id"] as? Int, let title = dict["title"] as? String else { return nil }
                    return BookshelfFooterItem(id: id, title: title)
                }
                if !parsedFooters.isEmpty && self.bookshelfFooterItems != parsedFooters {
                    self.bookshelfFooterItems = parsedFooters
                }
                self.bookshelfHasSort = obj["hasSort"] as? Bool ?? false
                self.bookshelfHasAddShelf = obj["hasAddShelf"] as? Bool ?? false
                if !parsedBooks.isEmpty {
                    self.fetchMissingBookshelfCovers(for: parsedBooks, from: view)
                }
                completion?(!parsedBooks.isEmpty)
            }
        }
    }

    private func fetchMissingBookshelfCovers(for books: [BookshelfBookItem], from view: WKWebView) {
        let baseURL = view.url
        let missing = books.map(\.imageURL).filter { !$0.isEmpty && bookshelfCoverImages[$0] == nil }
        guard !missing.isEmpty else { return }
        view.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
            let config = URLSessionConfiguration.default
            config.httpCookieStorage?.removeCookies(since: .distantPast)
            for cookie in cookies {
                config.httpCookieStorage?.setCookie(cookie)
            }
            let session = URLSession(configuration: config)
            for urlStr in Set(missing) {
                let resolvedURL = URL(string: urlStr, relativeTo: baseURL)?.absoluteURL ?? URL(string: urlStr)
                guard let url = resolvedURL else { continue }
                session.dataTask(with: url) { data, _, _ in
                    guard let data = data, let img = UIImage(data: data) else { return }
                    DispatchQueue.main.async {
                        self?.bookshelfCoverImages[urlStr] = img
                    }
                }.resume()
            }
        }
    }

    func clickBookshelfBook(index: Int) {
        let js = """
        (function() {
            var cards = document.querySelectorAll('.book_textbook');
            var card = cards[\(index)];
            if (!card) return false;
            var target = card.querySelector('.book_img img') || card.querySelector('.book_img') || card;
            target.click();
            return true;
        })()
        """
        currentView?.evaluateJavaScript(js, completionHandler: nil)
    }

    func clickBookshelfFilter(index: Int) {
        let js = """
        (function() {
            var btns = document.querySelectorAll('#filter_sub button.menu_style');
            if (btns[\(index)]) { btns[\(index)].click(); return true; }
            return false;
        })()
        """
        currentView?.evaluateJavaScript(js) { [weak self] _, _ in
            self?.scheduleBookshelfRefresh(allowClearIfEmpty: true)
        }
    }

    func clickBookshelfFooter(index: Int) {
        showWebBookshelfFallback = true
        let js = """
        (function() {
            var btns = document.querySelectorAll('#footer .footer_btn');
            if (btns[\(index)]) { btns[\(index)].click(); return true; }
            return false;
        })()
        """
        currentView?.evaluateJavaScript(js, completionHandler: nil)
    }

    func clickBookshelfSort() {
        showWebBookshelfFallback = true
        currentView?.evaluateJavaScript("document.getElementById('sort_btn')?.click();", completionHandler: nil)
    }

    func clickBookshelfAddShelf() {
        showWebBookshelfFallback = true
        currentView?.evaluateJavaScript("document.querySelector('.mb_add_icon')?.click();", completionHandler: nil)
    }

    func load(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        currentView?.load(URLRequest(url: url))
    }

    func captureSnapshot(completion: @escaping (UIImage?) -> Void) {
        guard let webView = currentView, webView.bounds.width > 0, webView.bounds.height > 0 else {
            completion(nil)
            return
        }
        let config = WKSnapshotConfiguration()
        config.rect = webView.bounds
        config.afterScreenUpdates = true
        webView.takeSnapshot(with: config) { image, _ in
            DispatchQueue.main.async {
                completion(image)
            }
        }
    }

    func runDOMDiagnostics(completion: @escaping (String) -> Void) {
        guard let webView = currentView else {
            completion("WebView がまだ準備できていません")
            return
        }
        webView.evaluateJavaScript(WebScripts.domDiagnostics) { result, error in
            let text: String
            if let error = error {
                text = "診断に失敗しました: \(error.localizedDescription)"
            } else if let string = result as? String {
                text = string
            } else {
                text = "診断結果を取得できませんでした"
            }
            DispatchQueue.main.async {
                completion(text)
            }
        }
    }
}

// MARK: - Web ペイン用ホスト（ポップアップ／小問を同じペイン内に重ねる）

final class WebPaneHostView: UIView {
    let mainWebView: WKWebView
    private(set) var popupWebViews: [WKWebView] = []
    private let popupHeader = UIView()
    private let backButton = UIButton(type: .system)
    private let titleLabel = UILabel()
    private let headerHeight: CGFloat = 36

    var onPopupChange: ((WKWebView?) -> Void)?
    var hidePopupHeader: Bool = true {
        didSet {
            if oldValue != hidePopupHeader {
                setNeedsLayout()
                popupHeader.isHidden = hidePopupHeader || popupWebViews.isEmpty
            }
        }
    }

    var activeWebView: WKWebView {
        popupWebViews.last ?? mainWebView
    }

    init(mainWebView: WKWebView) {
        self.mainWebView = mainWebView
        super.init(frame: .zero)
        backgroundColor = .white
        clipsToBounds = true

        addSubview(mainWebView)

        popupHeader.backgroundColor = UIColor.secondarySystemBackground
        popupHeader.isHidden = true
        let separator = UIView()
        separator.backgroundColor = UIColor.separator
        separator.translatesAutoresizingMaskIntoConstraints = false
        popupHeader.addSubview(separator)

        var config = UIButton.Configuration.plain()
        config.title = "教材に戻る"
        config.image = UIImage(systemName: "chevron.backward")
        config.imagePadding = 4
        config.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
        backButton.configuration = config
        backButton.addTarget(self, action: #selector(handleBackTapped), for: .touchUpInside)
        backButton.translatesAutoresizingMaskIntoConstraints = false
        popupHeader.addSubview(backButton)

        titleLabel.font = UIFont.preferredFont(forTextStyle: .footnote)
        titleLabel.textColor = UIColor.secondaryLabel
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        popupHeader.addSubview(titleLabel)

        NSLayoutConstraint.activate([
            backButton.leadingAnchor.constraint(equalTo: popupHeader.leadingAnchor, constant: 4),
            backButton.centerYAnchor.constraint(equalTo: popupHeader.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: backButton.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(equalTo: popupHeader.trailingAnchor, constant: -12),
            titleLabel.centerYAnchor.constraint(equalTo: popupHeader.centerYAnchor),
            separator.leadingAnchor.constraint(equalTo: popupHeader.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: popupHeader.trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: popupHeader.bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5)
        ])

        addSubview(popupHeader)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func pushPopup(_ webView: WKWebView) {
        popupWebViews.append(webView)
        addSubview(webView)
        popupHeader.isHidden = hidePopupHeader
        bringSubviewToFront(popupHeader)
        bringSubviewToFront(webView)
        updateTitle(webView.title)
        setNeedsLayout()
        layoutIfNeeded()
        onPopupChange?(activeWebView)
    }

    func closeTopPopup() {
        guard let top = popupWebViews.popLast() else { return }
        top.stopLoading()
        top.navigationDelegate = nil
        top.uiDelegate = nil
        top.removeFromSuperview()
        if let next = popupWebViews.last {
            popupHeader.isHidden = hidePopupHeader
            updateTitle(next.title)
            bringSubviewToFront(popupHeader)
            bringSubviewToFront(next)
        } else {
            popupHeader.isHidden = true
            titleLabel.text = ""
        }
        setNeedsLayout()
        onPopupChange?(activeWebView)
    }

    func closeSpecificPopup(_ webView: WKWebView) {
        guard let idx = popupWebViews.firstIndex(where: { $0 === webView }) else { return }
        let removed = popupWebViews.remove(at: idx)
        removed.stopLoading()
        removed.navigationDelegate = nil
        removed.uiDelegate = nil
        removed.removeFromSuperview()
        if let next = popupWebViews.last {
            popupHeader.isHidden = hidePopupHeader
            updateTitle(next.title)
            bringSubviewToFront(popupHeader)
            bringSubviewToFront(next)
        } else {
            popupHeader.isHidden = true
            titleLabel.text = ""
        }
        setNeedsLayout()
        onPopupChange?(activeWebView)
    }

    func closeAllPopups() {
        while !popupWebViews.isEmpty {
            closeTopPopup()
        }
    }

    func updateTitle(_ title: String?) {
        let trimmed = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        titleLabel.text = trimmed.isEmpty ? "小問 / 別タブ" : trimmed
    }

    @objc private func handleBackTapped() {
        closeTopPopup()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        mainWebView.frame = bounds
        let effectiveHeaderHeight: CGFloat = (hidePopupHeader || popupWebViews.isEmpty) ? 0 : headerHeight
        popupHeader.frame = CGRect(x: 0, y: 0, width: bounds.width, height: effectiveHeaderHeight)
        popupHeader.isHidden = (effectiveHeaderHeight == 0)
        let contentFrame = CGRect(x: 0, y: effectiveHeaderHeight, width: bounds.width, height: max(bounds.height - effectiveHeaderHeight, 0))
        for popup in popupWebViews {
            popup.frame = contentFrame
        }
    }
}

// MARK: - StudyWebView

struct StudyWebView: UIViewRepresentable {
    @ObservedObject var model: WebViewModel
    let userAgentMode: UserAgentMode
    let isDarkModeInvert: Bool
    let useBuiltInFocusCSS: Bool
    let isFocusCSSEnabled: Bool
    let focusCSS: String
    var topContentInset: CGFloat = 0
    var bottomContentInset: CGFloat = 0

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WebPaneHostView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        configure(webView, coordinator: context.coordinator, userAgent: userAgentMode.userAgent)

        let host = WebPaneHostView(mainWebView: webView)
        host.onPopupChange = { [weak coordinator = context.coordinator] active in
            coordinator?.activeWebViewChanged(to: active)
        }

        context.coordinator.hostView = host
        context.coordinator.webView = webView
        model.webView = webView
        model.activeWebView = webView
        model.onClosePopup = { [weak host] in
            host?.closeAllPopups()
        }

        let target = StudySessionStore.loadLastStudyTarget()
        let targetURL = target?.url ?? URL(string: WebViewModel.homeURLString)
        if let p = target?.pendingPrintPage {
            model.schedulePendingPaperJump(page: p)
        }
        if let url = targetURL {
            StudyCookieVault.restore(into: configuration.websiteDataStore.httpCookieStore) {
                webView.load(URLRequest(url: url))
            }
        }
        return host
    }

    private func configure(_ webView: WKWebView, coordinator: Coordinator, userAgent: String?) {
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent = userAgent
        let initialBg: UIColor = isDarkModeInvert
            ? UIColor(red: 0.078, green: 0.082, blue: 0.090, alpha: 1.0)
            : .white
        webView.isOpaque = true
        webView.backgroundColor = initialBg
        webView.scrollView.backgroundColor = initialBg
        // iOS が safeArea を自動で contentInset に加算すると固定ビューアが上下にズレるため無効化
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        let tapRecognizer = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleWebTap))
        tapRecognizer.cancelsTouchesInView = false
        tapRecognizer.delegate = coordinator
        webView.addGestureRecognizer(tapRecognizer)
    }

    func updateUIView(_ host: WebPaneHostView, context: Context) {
        context.coordinator.parent = self
        let mainWebView = host.mainWebView
        model.webView = mainWebView
        model.activeWebView = host.activeWebView
        model.onClosePopup = { [weak host] in
            host?.closeAllPopups()
        }

        if context.coordinator.lastUserAgentMode != userAgentMode {
            let isFirst = (context.coordinator.lastUserAgentMode == nil)
            context.coordinator.lastUserAgentMode = userAgentMode
            mainWebView.customUserAgent = userAgentMode.userAgent
            for popup in host.popupWebViews {
                popup.customUserAgent = userAgentMode.userAgent
            }
            if !isFirst && mainWebView.url != nil {
                mainWebView.reload()
            }
        }

        let effectiveCSS = Self.combinedCSS(
            useBuiltIn: useBuiltInFocusCSS,
            darkModeInvert: isDarkModeInvert,
            customEnabled: isFocusCSSEnabled,
            customCSS: focusCSS
        )
        host.hidePopupHeader = true
        let webBg: UIColor = isDarkModeInvert
            ? UIColor(red: 0.078, green: 0.082, blue: 0.090, alpha: 1.0)
            : .white
        host.backgroundColor = webBg
        let inset = UIEdgeInsets(top: topContentInset, left: 0, bottom: bottomContentInset, right: 0)
        for view in [mainWebView] + host.popupWebViews {
            view.backgroundColor = webBg
            view.scrollView.backgroundColor = webBg
            view.scrollView.contentInsetAdjustmentBehavior = .never
            let needsZeroSnap = (inset == .zero && view.scrollView.contentOffset != .zero)
            if view.scrollView.contentInset != inset || needsZeroSnap {
                let wasAtTop = view.scrollView.contentOffset.y <= -view.scrollView.contentInset.top + 2
                view.scrollView.contentInset = inset
                view.scrollView.scrollIndicatorInsets = inset
                if inset == .zero {
                    view.scrollView.contentOffset = .zero
                } else if wasAtTop {
                    view.scrollView.contentOffset = CGPoint(x: view.scrollView.contentOffset.x, y: -inset.top)
                }
            }
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                view.scrollView.topEdgeEffect.style = .hard
                view.scrollView.topEdgeEffect.isHidden = false
            }
            #endif
        }
        context.coordinator.applyFocusCSS(css: effectiveCSS, to: mainWebView, popups: host.popupWebViews)
    }

    static func combinedCSS(useBuiltIn: Bool, darkModeInvert: Bool, customEnabled: Bool, customCSS: String) -> String {
        var parts: [String] = []
        if useBuiltIn {
            parts.append(WebScripts.builtInFocusCSS)
        }
        if darkModeInvert {
            parts.append(WebScripts.darkModeWebCSS)
        }
        if customEnabled {
            let trimmed = customCSS.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                parts.append(trimmed)
            }
        }
        return parts.joined(separator: "\n")
    }

    static func dismantleUIView(_ host: WebPaneHostView, coordinator: Coordinator) {
        host.closeAllPopups()
        host.mainWebView.navigationDelegate = nil
        host.mainWebView.uiDelegate = nil
        host.mainWebView.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, UIGestureRecognizerDelegate {
        var parent: StudyWebView
        weak var hostView: WebPaneHostView?
        weak var webView: WKWebView?
        var lastUserAgentMode: UserAgentMode?
        private var lastCSS: String?
        private var resignObserver: NSObjectProtocol?

        init(_ parent: StudyWebView) {
            self.parent = parent
            super.init()
            resignObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.willResignActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                guard let self = self,
                      let active = self.hostView?.activeWebView ?? self.webView else { return }
                if let urlStr = active.url?.absoluteString {
                    StudySessionStore.saveLastStudyURL(urlStr)
                }
                StudyCookieVault.save(from: active.configuration.websiteDataStore.httpCookieStore)
            }
        }

        deinit {
            if let obs = resignObserver {
                NotificationCenter.default.removeObserver(obs)
            }
        }

        func activeWebViewChanged(to active: WKWebView?) {
            parent.model.activeWebView = active ?? webView
            parent.model.hasPopup = !(hostView?.popupWebViews.isEmpty ?? true)
            if let active = active {
                updateNavigationState(active)
            }
        }

        @objc func handleWebTap() {
            CanvasToolPicker.shared.yieldForWebInput()
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return true
        }

        // MARK: 集中 CSS

        func applyFocusCSS(css: String, to webView: WKWebView, popups: [WKWebView]) {
            if lastCSS == css && lastCSS != nil {
                return
            }
            let isFirstCall = (lastCSS == nil)
            lastCSS = css

            let controller = webView.configuration.userContentController
            controller.removeAllUserScripts()
            let hasCSS = !css.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if hasCSS {
                let userScript = WKUserScript(
                    source: WebScripts.focusCSSUserScript(css: css),
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
                controller.addUserScript(userScript)
            }

            if isFirstCall { return }
            let js = hasCSS ? WebScripts.applyFocusCSS(css: css) : WebScripts.removeFocusCSS
            if webView.url != nil {
                webView.evaluateJavaScript(js, completionHandler: nil)
            }
            for popup in popups where popup.url != nil {
                popup.evaluateJavaScript(js, completionHandler: nil)
            }
        }

        // MARK: WKNavigationDelegate

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            if !parent.model.isLoading {
                parent.model.isLoading = true
            }
            if parent.model.lastErrorMessage != nil {
                parent.model.lastErrorMessage = nil
            }
            updateNavigationState(webView)
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            updateNavigationState(webView)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if parent.model.isLoading {
                parent.model.isLoading = false
            }
            updateNavigationState(webView)
            if webView === self.webView {
                // 紙面ビューアへの遷移待ちのページジャンプがあれば実行する。
                parent.model.mainWebViewDidFinishLoading()
            }
            parent.model.slideWebViewDidFinishLoading(webView)
            if let url = webView.url, let host = url.host?.lowercased() {
                StudyCodeEngine.learn(from: url.absoluteString)
                if AppConfig.cookieDomains.contains(where: { !$0.isEmpty && host.contains($0.lowercased()) }) {
                    StudyCookieVault.save(from: webView.configuration.websiteDataStore.httpCookieStore)
                }
                let isLoginHost = AppConfig.sessionHostKeywords.contains(where: { !$0.isEmpty && host.contains($0.lowercased()) })
                let isLoginPath = AppConfig.loginPagePathKeywords.contains(where: { !$0.isEmpty && url.path.contains($0) })
                let cbID = AppConfig.autoLoginCheckboxID
                if isLoginHost && isLoginPath && !cbID.isEmpty {
                    let safeID = cbID.replacingOccurrences(of: "'", with: "")
                    webView.evaluateJavaScript(
                        "(function(){var cb=document.getElementById('\(safeID)');if(cb&&!cb.checked){cb.click();}})();"
                    )
                }
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if parent.model.isLoading {
                parent.model.isLoading = false
            }
            if webView === (hostView?.activeWebView ?? self.webView) {
                parent.model.cancelSlideLoaderWatchdog()
            }
            record(error: error)
            updateNavigationState(webView)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if parent.model.isLoading {
                parent.model.isLoading = false
            }
            if webView === (hostView?.activeWebView ?? self.webView) {
                parent.model.cancelSlideLoaderWatchdog()
            }
            record(error: error)
            updateNavigationState(webView)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            parent.model.isLoading = false
            parent.model.lastErrorMessage = "WebView が再起動しました。再読み込みします。"
            webView.reload()
        }

        private func record(error: Error) {
            let nsError = error as NSError
            if nsError.code == NSURLErrorCancelled && nsError.domain == NSURLErrorDomain {
                return
            }
            parent.model.lastErrorMessage = error.localizedDescription
        }

        private func updateNavigationState(_ webView: WKWebView) {
            guard webView === (hostView?.activeWebView ?? self.webView) else { return }
            let model = parent.model
            if model.canGoBack != webView.canGoBack {
                model.canGoBack = webView.canGoBack
            }
            if model.canGoForward != webView.canGoForward {
                model.canGoForward = webView.canGoForward
            }
            if let urlString = webView.url?.absoluteString {
                if model.currentURLString != urlString {
                    model.currentURLString = urlString
                }
                StudyCodeEngine.learn(from: urlString)
                let slideKey = AppConfig.slideViewerPath.isEmpty ? "__disabled__" : AppConfig.slideViewerPath
                let isSlide = urlString.contains(slideKey)
                let isBook = !isSlide && AppConfig.studyPagePathKeywords.contains(where: { !$0.isEmpty && urlString.contains($0) })
                if isSlide || isBook {
                    StudySessionStore.saveLastStudyURL(urlString)
                }
                if model.isBookViewer != isBook {
                    model.isBookViewer = isBook
                }
                if isSlide || isBook || model.isLoginPageURL(urlString) {
                    model.clearBookshelfOverlay()
                } else {
                    model.scheduleBookshelfRefresh(allowClearIfEmpty: !model.isBookshelfURL(urlString))
                }
                if model.isSlideViewer != isSlide {
                    model.isSlideViewer = isSlide
                    hostView?.hidePopupHeader = true
                    if isSlide {
                        model.startSlideStatusPolling()
                    } else {
                        model.stopSlideStatusPolling()
                        model.closeSlideDrawer()
                        model.availableSlideTabs = []
                        model.slideTimerText = ""
                        model.hasSlideContents = false
                        model.slideContentsLinks = []
                        model.showSlideContentsMenu = false
                        model.currentSlideTextbookPage = 0
                    }
                } else if isSlide {
                    model.refreshSlideStatus()
                }
            }
            let title = webView.title ?? ""
            if model.pageTitle != title {
                model.pageTitle = title
            }
            if hostView?.popupWebViews.contains(where: { $0 === webView }) == true {
                hostView?.updateTitle(title)
            }
        }

        // MARK: WKUIDelegate

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard let host = hostView else {
                if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                    webView.load(URLRequest(url: url))
                }
                return nil
            }
            // window.open('', ...) + document.write / location.href や target="_blank" に完全対応
            let popup = WKWebView(frame: .zero, configuration: configuration)
            popup.navigationDelegate = self
            popup.uiDelegate = self
            popup.allowsBackForwardNavigationGestures = true
            popup.customUserAgent = parent.userAgentMode.userAgent
            let popupBg: UIColor = parent.isDarkModeInvert
                ? UIColor(red: 0.078, green: 0.082, blue: 0.090, alpha: 1.0)
                : .white
            popup.isOpaque = true
            popup.backgroundColor = popupBg
            popup.scrollView.backgroundColor = popupBg
            popup.scrollView.contentInsetAdjustmentBehavior = .never

            let tapRecognizer = UITapGestureRecognizer(target: self, action: #selector(handleWebTap))
            tapRecognizer.cancelsTouchesInView = false
            tapRecognizer.delegate = self
            popup.addGestureRecognizer(tapRecognizer)

            host.pushPopup(popup)
            return popup
        }

        func webViewDidClose(_ webView: WKWebView) {
            hostView?.closeSpecificPopup(webView)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping () -> Void
        ) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                completionHandler()
            })
            if !presentOverlay(alert, from: webView) {
                completionHandler()
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (Bool) -> Void
        ) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "キャンセル", style: .cancel) { _ in
                completionHandler(false)
            })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                completionHandler(true)
            })
            if !presentOverlay(alert, from: webView) {
                completionHandler(false)
            }
        }

        private func presentOverlay(_ alert: UIAlertController, from webView: WKWebView) -> Bool {
            guard let presenter = presenter(for: webView) else { return false }
            presenter.present(alert, animated: true, completion: nil)
            return true
        }

        private func presenter(for webView: WKWebView) -> UIViewController? {
            if let top = UIApplication.topViewController() {
                return top
            }
            var candidate = webView.window?.rootViewController
            while let presented = candidate?.presentedViewController {
                candidate = presented
            }
            return candidate
        }
    }
}

// MARK: - 最前面の ViewController

extension UIApplication {
    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let activeScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard let window = activeScene?.windows.first(where: { $0.isKeyWindow }) ?? activeScene?.windows.first else {
            return nil
        }
        var top = window.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        if let navigation = top as? UINavigationController {
            return navigation.visibleViewController ?? navigation
        }
        if let tab = top as? UITabBarController {
            return tab.selectedViewController ?? tab
        }
        return top
    }
}
