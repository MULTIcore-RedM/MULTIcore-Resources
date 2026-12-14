Locales = Locales or {}
Locales['zh'] = {
    -- in the world
    ['blip_label'] = "彩票",
    ['target_label'] = "彩票",

    -- the menu
    ['title'] = "边疆彩票",
    ['subtitle'] = "试试手气",
    ['jackpot'] = "当前奖池",
    ['next_draw'] = "下次开奖：%s后",
    ['drawing_now'] = "正在开奖……",
    ['share'] = "你在奖池中的份额",
    ['stat_players'] = "参与人数",
    ['stat_sold'] = "已售彩票",
    ['stat_yours'] = "你的彩票",
    ['limit'] = "每轮最多 %s 张彩票",
    ['no_limit'] = "彩票数量不限",
    ['winnings_waiting'] = "待领取奖金：$%s",
    ['btn_buy'] = "购买彩票",
    ['btn_claim'] = "领取奖金",
    ['btn_close'] = "关闭",
    ['hint_esc'] = "Esc：关闭",
    ['winners_title'] = "近期得主",
    ['no_winners'] = "尚无得主，快来拔得头筹。",
    ['footer'] = "公平随机开奖，祝你好运！",

    -- buying
    ['confirm_title'] = "购买一张彩票？",
    ['confirm_text'] = "该彩票将参加下一次开奖。",
    ['confirm_cost'] = "价格：$%s",
    ['btn_confirm'] = "购买",
    ['btn_cancel'] = "取消",

    -- ticket animation
    ['ticket_admit'] = "限一人",
    ['ticket_keep'] = "请妥善保管此票",
    ['ticket_serial'] = "第 %s 号",
    ['ticket_draw'] = "开奖",
    ['ticket_stamp'] = "已售",
    ['ticket_done'] = "彩票已购买",
    ['ticket_number'] = "彩票 #%s",
    ['good_luck'] = "祝你好运！",

    -- payout animation
    ['payout_label'] = "派奖",
    ['payout_sub'] = "已存入你的现金",
    ['payout_stamp'] = "已兑付",

    -- time
    ['time_less_minute'] = "不到一分钟",
    ['time_minute'] = "1 分钟",
    ['time_minutes'] = "%s 分钟",
    ['time_hours'] = "%s 小时 %s 分",

    -- notifications
    ['n_title'] = "彩票",
    ['n_bought'] = "彩票已购买！祝你好运！",
    ['n_no_money'] = "现金不足。一张彩票售价 $%s。",
    ['n_max_tickets'] = "你本轮持有的彩票已达上限（%s）。",
    ['n_drawing'] = "正在开奖，请稍后再试。",
    ['n_failed'] = "出了点问题，请重试。",
    ['n_no_winnings'] = "你没有可领取的奖金。",
    ['n_claimed'] = "恭喜！你领取了 $%s！",
    ['n_winner_title'] = "彩票得主！",
    ['n_winner'] = "%s 中了彩票！奖金：$%s",
    ['n_you_won'] = "你中了 $%s 的彩票奖金！可在任意彩票商处领取。",
    ['n_waiting'] = "你有 $%s 的彩票奖金待领取，可在任意彩票商处领取。",
    ['n_no_winner'] = "本轮无人中奖，$%s 奖池滚入下一轮。",
    ['n_no_winner_reset'] = "本轮无人中奖。",
    ['n_not_enough_players'] = "参与人数不足，无法开奖：还需 %s 人。%s后再试。",
    ['n_drawing_soon'] = "彩票将在一分钟内开奖！",

    -- admin
    ['a_admin_only'] = "仅限管理员。",
    ['a_usage'] = "用法：/%s draw | add <金额> | reset | status | payouttest [金额] | tickettest [数量]",
    ['a_not_ready'] = "彩票系统仍在加载中。",
    ['a_forced'] = "管理员已强制开奖。",
    ['a_already_drawing'] = "已在开奖中。",
    ['a_added'] = "已向奖池添加 $%s。",
    ['a_bad_amount'] = "请输入大于 0 的整数金额。",
    ['a_reset'] = "彩票已重置。",
    ['a_status'] = "第 %s 轮：奖池 $%s，下次开奖 %s后，%s 名玩家，%s 张彩票，$%s 未领取。",

    -- Discord
    ['w_ticket_title'] = "彩票已购买",
    ['w_ticket_desc'] = "**%s** 买了一张彩票！",
    ['w_their_tickets'] = "其持有彩票",
    ['w_total_tickets'] = "已售彩票",
    ['w_jackpot'] = "当前奖池",
    ['w_winner_title'] = "彩票得主！",
    ['w_winner_desc'] = "**%s** 中了彩票！",
    ['w_prize'] = "奖金",
    ['w_tax'] = "税",
    ['w_players'] = "玩家",
    ['w_tickets'] = "彩票",
    ['w_no_winner_title'] = "本轮无人中奖",
    ['w_rolls_over'] = "奖池滚入下一轮",
    ['w_new_jackpot'] = "新奖池",
}
