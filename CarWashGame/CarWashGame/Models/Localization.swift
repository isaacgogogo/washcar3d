import Foundation

public enum L10nKey: String {
    case gameTitle
    case gameSubtitle
    case startShift
    case resumeWash
    case shopTitle
    case albumTitle
    case radarScan
    case nextStage
    case finishWash
    case stageComplete
    case baseFee
    case cleanliness
    case tipBonus
    case earnedTotal
    case bayRank
    case upgradeBay
    case maxLevel
    case toolUpgrades
    case bayExpansion
    case washedCountFormat
    case commuteTip
    case bayLevel1Name
    case bayLevel2Name
    case bayLevel3Name
    case bayLevel4Name
    case bayLevel1Desc
    case bayLevel2Desc
    case bayLevel3Desc
    case bayLevel4Desc
    case stagePreRinse
    case stageSnowFoam
    case stageHandScrub
    case stagePowerRinse
    case stageDrySqueegee
    case stageWaxPolish
    case goalPreRinse
    case goalSnowFoam
    case goalHandScrub
    case goalPowerRinse
    case goalDrySqueegee
    case goalWaxPolish
    case toolNozzle
    case toolFoam
    case toolMitt
    case toolTowel
    case toolWax
    case toolNozzleDesc
    case toolFoamDesc
    case toolMittDesc
    case toolTowelDesc
    case toolWaxDesc
    case angleFront
    case angleSide
    case angleRear
    case angleTop
    case notEnoughCoins
}

public struct L10n {
    public static func t(_ key: L10nKey) -> String {
        switch key {
        case .gameTitle: return "ピカピカ洗車屋 3D"
        case .gameSubtitle: return "街角からはじめる手洗い洗車店"
        case .startShift: return "開店する"
        case .resumeWash: return "お店にもどる"
        case .shopTitle: return "店づくり"
        case .albumTitle: return "カラー図鑑"
        case .radarScan: return "汚れチェック"
        case .nextStage: return "この工程を終える"
        case .finishWash: return "仕上げて納車"
        case .stageComplete: return "工程クリア！✨"
        case .baseFee: return "基本洗車料金"
        case .cleanliness: return "仕上がり度"
        case .tipBonus: return "チップ"
        case .earnedTotal: return "今回の売上"
        case .bayRank: return "店舗ランク"
        case .upgradeBay: return "店舗をグレードアップ"
        case .maxLevel: return "MAX達成"
        case .toolUpgrades: return "洗車ツール強化"
        case .bayExpansion: return "店舗＆来客ラインナップ"
        case .washedCountFormat: return "洗車回数: %d回"
        case .commuteTip: return "車を押さえて洗う・背景ドラッグで見回す"
        case .bayLevel1Name: return "Lv.1 街角の手洗いブース"
        case .bayLevel2Name: return "Lv.2 屋根付き精洗ガレージ"
        case .bayLevel3Name: return "Lv.3 ネオン輝く都市洗車工房"
        case .bayLevel4Name: return "Lv.4 東京フラッグシップ店"
        case .bayLevel1Desc: return "限定：塵芥収集車"
        case .bayLevel2Desc: return "限定：4WDピックアップ"
        case .bayLevel3Desc: return "限定：パトカー"
        case .bayLevel4Desc: return "限定：クラシック・ビンテージ"
        case .stagePreRinse: return "1. 予洗い"
        case .stageSnowFoam: return "2. 泡かけ"
        case .stageHandScrub: return "3. 手洗い"
        case .stagePowerRinse: return "4. 高圧すすぎ"
        case .stageDrySqueegee: return "5. 拭き上げ"
        case .stageWaxPolish: return "6. 艶ワックス"
        case .goalPreRinse: return "泥汚れを水でしっかり洗い流そう！"
        case .goalSnowFoam: return "ボディ全体をモコモコの泡で包もう！"
        case .goalHandScrub: return "ミトンでなぞって頑固な水垢を落とそう！"
        case .goalPowerRinse: return "高圧ジェットで泡を一気に吹き飛ばそう！"
        case .goalDrySqueegee: return "水滴とガラスの曇りを拭き上げよう！"
        case .goalWaxPolish: return "ワックスを塗り込んで鏡面仕上げにしよう！"
        case .toolNozzle: return "高圧ジェットノズル"
        case .toolFoam: return "スノーフォームガン"
        case .toolMitt: return "極細ムートンミトン"
        case .toolTowel: return "プロ吸水クロス＆ワイパー"
        case .toolWax: return "鏡面ポリッシャー"
        case .toolNozzleDesc: return "噴射幅・水圧UPで泥と泡を秒速リセット"
        case .toolFoamDesc: return "泡の噴射範囲が拡大＆モチモチ泡に進化"
        case .toolMittDesc: return "手洗いの汚れ落ち＆ホイール洗浄力がUP"
        case .toolTowelDesc: return "一拭きで広範囲の水滴・窓の水膜をカット"
        case .toolWaxDesc: return "艶出しスピードUP＋お客様チップ倍率UP！"
        case .angleFront: return "前"
        case .angleSide: return "横"
        case .angleRear: return "後ろ"
        case .angleTop: return "上"
        case .notEnoughCoins: return "お金が足りません"
        }
    }
}
