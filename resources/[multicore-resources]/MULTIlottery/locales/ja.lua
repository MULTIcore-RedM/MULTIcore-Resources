Locales = Locales or {}
Locales['ja'] = {
    -- in the world
    ['blip_label'] = "宝くじ",
    ['target_label'] = "宝くじ売り場",

    -- the menu
    ['title'] = "フロンティア宝くじ",
    ['subtitle'] = "運試しをどうぞ",
    ['jackpot'] = "現在のジャックポット",
    ['next_draw'] = "次回抽選まで %s",
    ['drawing_now'] = "抽選中...",
    ['share'] = "賞金プールでのあなたの取り分",
    ['stat_players'] = "参加者",
    ['stat_sold'] = "販売枚数",
    ['stat_yours'] = "あなたのくじ",
    ['limit'] = "1回につき最大 %s 枚まで",
    ['no_limit'] = "購入枚数の制限なし",
    ['winnings_waiting'] = "未受け取りの賞金：$%s",
    ['btn_buy'] = "くじを買う",
    ['btn_claim'] = "賞金を受け取る",
    ['btn_close'] = "閉じる",
    ['hint_esc'] = "Esc：閉じる",
    ['winners_title'] = "最近の当選者",
    ['no_winners'] = "当選者はまだいません。最初の一人になろう。",
    ['footer'] = "公正でランダムな抽選。幸運を祈る！",

    -- buying
    ['confirm_title'] = "宝くじを買いますか？",
    ['confirm_text'] = "このくじは次回の抽選に参加します。",
    ['confirm_cost'] = "価格：$%s",
    ['btn_confirm'] = "購入",
    ['btn_cancel'] = "キャンセル",

    -- ticket animation
    ['ticket_admit'] = "一名様有効",
    ['ticket_keep'] = "大切に保管すること",
    ['ticket_serial'] = "No. %s",
    ['ticket_draw'] = "抽選",
    ['ticket_stamp'] = "販売済",
    ['ticket_done'] = "購入完了",
    ['ticket_number'] = "くじ #%s",
    ['good_luck'] = "幸運を祈る！",

    -- payout animation
    ['payout_label'] = "払い戻し",
    ['payout_sub'] = "所持金に追加されました",
    ['payout_stamp'] = "支払済",

    -- time
    ['time_less_minute'] = "1分未満",
    ['time_minute'] = "1分",
    ['time_minutes'] = "%s分",
    ['time_hours'] = "%s時間%s分",

    -- notifications
    ['n_title'] = "宝くじ",
    ['n_bought'] = "くじを購入しました！幸運を祈る！",
    ['n_no_money'] = "現金が足りません。くじは1枚 $%s です。",
    ['n_max_tickets'] = "今回購入できる上限枚数に達しています（%s）。",
    ['n_drawing'] = "抽選中です。少し待ってから再度お試しください。",
    ['n_failed'] = "問題が発生しました。もう一度お試しください。",
    ['n_no_winnings'] = "受け取れる賞金はありません。",
    ['n_claimed'] = "おめでとう！$%s を受け取りました！",
    ['n_winner_title'] = "宝くじ当選者！",
    ['n_winner'] = "%s が宝くじに当選！賞金：$%s",
    ['n_you_won'] = "宝くじで $%s が当たりました！どの売り場でも受け取れます。",
    ['n_waiting'] = "未受け取りの宝くじ賞金が $%s あります。どの売り場でも受け取れます。",
    ['n_no_winner'] = "今回は当選者なし。$%s のジャックポットは次回に持ち越しです。",
    ['n_no_winner_reset'] = "今回は当選者なし。",
    ['n_not_enough_players'] = "参加者不足のため抽選できません：あと %s 人必要です。次の試行まで %s。",
    ['n_drawing_soon'] = "宝くじの抽選まで1分を切りました！",

    -- admin
    ['a_admin_only'] = "管理者専用です。",
    ['a_usage'] = "使い方：/%s draw | add <金額> | reset | status | payouttest [金額] | tickettest [枚数]",
    ['a_not_ready'] = "宝くじはまだ読み込み中です。",
    ['a_forced'] = "管理者が抽選を強制実行しました。",
    ['a_already_drawing'] = "すでに抽選中です。",
    ['a_added'] = "ジャックポットに $%s を追加しました。",
    ['a_bad_amount'] = "0より大きい整数の金額を指定してください。",
    ['a_reset'] = "宝くじをリセットしました。",
    ['a_status'] = "第%s回：ジャックポット $%s、次回抽選まで %s、参加者 %s 人、くじ %s 枚、未受け取り $%s。",

    -- Discord
    ['w_ticket_title'] = "くじ購入",
    ['w_ticket_desc'] = "**%s** が宝くじを購入しました！",
    ['w_their_tickets'] = "所持枚数",
    ['w_total_tickets'] = "販売枚数",
    ['w_jackpot'] = "現在のジャックポット",
    ['w_winner_title'] = "宝くじ当選者！",
    ['w_winner_desc'] = "**%s** が宝くじに当選しました！",
    ['w_prize'] = "賞金",
    ['w_tax'] = "税",
    ['w_players'] = "参加者",
    ['w_tickets'] = "くじ",
    ['w_no_winner_title'] = "当選者なし",
    ['w_rolls_over'] = "ジャックポット持ち越し",
    ['w_new_jackpot'] = "新ジャックポット",
}
