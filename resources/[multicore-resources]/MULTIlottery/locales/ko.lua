Locales = Locales or {}
Locales['ko'] = {
    -- in the world
    ['blip_label'] = "복권",
    ['target_label'] = "복권 판매",

    -- the menu
    ['title'] = "개척지 복권",
    ['subtitle'] = "운을 시험해 보세요",
    ['jackpot'] = "현재 잭팟",
    ['next_draw'] = "다음 추첨까지 %s",
    ['drawing_now'] = "추첨 진행 중...",
    ['share'] = "상금 풀 내 당신의 지분",
    ['stat_players'] = "참가자",
    ['stat_sold'] = "판매된 복권",
    ['stat_yours'] = "내 복권",
    ['limit'] = "회차당 최대 %s장",
    ['no_limit'] = "구매 제한 없음",
    ['winnings_waiting'] = "수령 대기 중인 상금: $%s",
    ['btn_buy'] = "복권 구매",
    ['btn_claim'] = "상금 수령",
    ['btn_close'] = "닫기",
    ['hint_esc'] = "Esc: 닫기",
    ['winners_title'] = "최근 당첨자",
    ['no_winners'] = "아직 당첨자가 없습니다. 첫 주인공이 되어 보세요.",
    ['footer'] = "공정한 무작위 추첨. 행운을 빕니다!",

    -- buying
    ['confirm_title'] = "복권을 구매하시겠습니까?",
    ['confirm_text'] = "이 복권은 다음 추첨에 참여합니다.",
    ['confirm_cost'] = "가격: $%s",
    ['btn_confirm'] = "구매",
    ['btn_cancel'] = "취소",

    -- ticket animation
    ['ticket_admit'] = "1인 유효",
    ['ticket_keep'] = "잘 보관하십시오",
    ['ticket_serial'] = "제 %s호",
    ['ticket_draw'] = "추첨",
    ['ticket_stamp'] = "판매됨",
    ['ticket_done'] = "복권 구매 완료",
    ['ticket_number'] = "복권 #%s",
    ['good_luck'] = "행운을 빕니다!",

    -- payout animation
    ['payout_label'] = "지급",
    ['payout_sub'] = "현금에 추가됨",
    ['payout_stamp'] = "지급 완료",

    -- time
    ['time_less_minute'] = "1분 미만",
    ['time_minute'] = "1분",
    ['time_minutes'] = "%s분",
    ['time_hours'] = "%s시간 %s분",

    -- notifications
    ['n_title'] = "복권",
    ['n_bought'] = "복권 구매 완료! 행운을 빕니다!",
    ['n_no_money'] = "현금이 부족합니다. 복권 한 장은 $%s입니다.",
    ['n_max_tickets'] = "이번 회차에 허용된 최대 매수를 이미 보유하고 있습니다 (%s).",
    ['n_drawing'] = "추첨이 진행 중입니다. 잠시 후 다시 시도하세요.",
    ['n_failed'] = "문제가 발생했습니다. 다시 시도해 주세요.",
    ['n_no_winnings'] = "수령할 상금이 없습니다.",
    ['n_claimed'] = "축하합니다! $%s를 수령했습니다!",
    ['n_winner_title'] = "복권 당첨자!",
    ['n_winner'] = "%s님이 복권에 당첨되었습니다! 상금: $%s",
    ['n_you_won'] = "복권에서 $%s에 당첨되었습니다! 아무 복권 판매상에게서 수령하세요.",
    ['n_waiting'] = "수령하지 않은 복권 상금 $%s가 있습니다. 아무 복권 판매상에게서 수령하세요.",
    ['n_no_winner'] = "이번 회차 당첨자가 없습니다. $%s 잭팟이 이월됩니다.",
    ['n_no_winner_reset'] = "이번 회차 당첨자가 없습니다.",
    ['n_not_enough_players'] = "복권 추첨 인원이 부족합니다: %s명 더 필요합니다. %s 후 다시 시도합니다.",
    ['n_drawing_soon'] = "복권 추첨까지 1분도 남지 않았습니다!",

    -- admin
    ['a_admin_only'] = "관리자 전용입니다.",
    ['a_usage'] = "사용법: /%s draw | add <금액> | reset | status | payouttest [금액] | tickettest [수량]",
    ['a_not_ready'] = "복권이 아직 로딩 중입니다.",
    ['a_forced'] = "관리자가 복권 추첨을 강제로 실행했습니다.",
    ['a_already_drawing'] = "이미 추첨이 진행 중입니다.",
    ['a_added'] = "잭팟에 $%s가 추가되었습니다.",
    ['a_bad_amount'] = "0보다 큰 정수 금액을 입력하세요.",
    ['a_reset'] = "복권이 초기화되었습니다.",
    ['a_status'] = "%s회차: 잭팟 $%s, 다음 추첨까지 %s, 참가자 %s명, 복권 %s장, 미수령 $%s.",

    -- Discord
    ['w_ticket_title'] = "복권 구매",
    ['w_ticket_desc'] = "**%s**님이 복권을 구매했습니다!",
    ['w_their_tickets'] = "보유 복권",
    ['w_total_tickets'] = "판매된 복권",
    ['w_jackpot'] = "현재 잭팟",
    ['w_winner_title'] = "복권 당첨자!",
    ['w_winner_desc'] = "**%s**님이 복권에 당첨되었습니다!",
    ['w_prize'] = "상금",
    ['w_tax'] = "세금",
    ['w_players'] = "참가자",
    ['w_tickets'] = "복권",
    ['w_no_winner_title'] = "복권 당첨자 없음",
    ['w_rolls_over'] = "잭팟 이월",
    ['w_new_jackpot'] = "새 잭팟",
}
