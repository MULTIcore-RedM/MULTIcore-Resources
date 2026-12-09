-- ============================================================
-- MULTIpoker :: hand evaluator, pots and splits (server)
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
--
-- Cards are numbers 0..51: rank = card // 4 + 2 (2..14, 14 = ace),
-- suit = card % 4 (0 clubs, 1 diamonds, 2 hearts, 3 spades).
-- Score(cards) takes 5 to 7 cards and gives one number for the best five
-- of them: a higher number is a better hand, equal numbers tie.
-- Money here is whole cents. No game state lives in this file.
-- ============================================================

MP = MP or {}
local H = {}
MP.Hand = H

local RANKS = '23456789TJQKA'
local SUITS = 'cdhs'

--- 'As', 'Td', '2c' ... (what the client is sent)
function H.Code(c)
    local r, s = c // 4 + 1, c % 4 + 1
    return RANKS:sub(r, r) .. SUITS:sub(s, s)
end

--- A new deck, shuffled (Fisher-Yates; math.random(1, i) is unbiased in Lua 5.4).
function H.Deck()
    local d = {}
    for c = 0, 51 do d[c + 1] = c end
    for i = 52, 2, -1 do
        local j = math.random(1, i)
        d[i], d[j] = d[j], d[i]
    end
    return d
end

-- highest card of a straight in a set of ranks (has[r] = true), the ace also counts low; 0 = none
local function straightHigh(has)
    for high = 14, 5, -1 do
        local ok = true
        for r = high, high - 4, -1 do
            if not has[r == 1 and 14 or r] then
                ok = false
                break
            end
        end
        if ok then return high end
    end
    return 0
end

--- Best five of the cards → score, category.
--- Categories: 0 high card, 1 pair, 2 two pair, 3 three of a kind, 4 straight,
--- 5 flush, 6 full house, 7 four of a kind, 8 straight flush.
--- The score is the category, then up to five ranks that break ties, in base 15.
function H.Score(cards)
    local cnt, bySuit = {}, { {}, {}, {}, {} }
    for r = 2, 14 do cnt[r] = 0 end
    for _, c in ipairs(cards) do
        local r, s = c // 4 + 2, c % 4 + 1
        cnt[r] = cnt[r] + 1
        local l = bySuit[s]
        l[#l + 1] = r
    end
    local flush
    for s = 1, 4 do
        if #bySuit[s] >= 5 then flush = bySuit[s] end
    end

    -- the highest n ranks held, leaving out the ranks in skip
    local function kickers(n, skip)
        local out = {}
        for r = 14, 2, -1 do
            if #out >= n then break end
            if cnt[r] > 0 and not (skip and skip[r]) then out[#out + 1] = r end
        end
        return out
    end

    local cat, t
    if flush then
        local has = {}
        for _, r in ipairs(flush) do has[r] = true end
        local high = straightHigh(has)
        if high > 0 then cat, t = 8, { high } end
    end
    if not cat then
        local quads, trips, twos = {}, {}, {}
        for r = 14, 2, -1 do
            if cnt[r] == 4 then quads[#quads + 1] = r
            elseif cnt[r] == 3 then trips[#trips + 1] = r
            elseif cnt[r] == 2 then twos[#twos + 1] = r end
        end
        if #quads > 0 then
            local k = kickers(1, { [quads[1]] = true })
            cat, t = 7, { quads[1], k[1] }
        elseif #trips > 0 and (#trips >= 2 or #twos > 0) then
            local p = trips[2] or 0
            if twos[1] and twos[1] > p then p = twos[1] end
            cat, t = 6, { trips[1], p }
        elseif flush then
            local f = {}
            for i, r in ipairs(flush) do f[i] = r end
            table.sort(f, function(a, b) return a > b end)
            cat, t = 5, { f[1], f[2], f[3], f[4], f[5] }
        else
            local has = {}
            for r = 2, 14 do
                if cnt[r] > 0 then has[r] = true end
            end
            local high = straightHigh(has)
            if high > 0 then
                cat, t = 4, { high }
            elseif #trips > 0 then
                local k = kickers(2, { [trips[1]] = true })
                cat, t = 3, { trips[1], k[1], k[2] }
            elseif #twos >= 2 then
                local k = kickers(1, { [twos[1]] = true, [twos[2]] = true })
                cat, t = 2, { twos[1], twos[2], k[1] }
            elseif #twos == 1 then
                local k = kickers(3, { [twos[1]] = true })
                cat, t = 1, { twos[1], k[1], k[2], k[3] }
            else
                cat, t = 0, kickers(5)
            end
        end
    end
    local score = cat
    for i = 1, 5 do score = score * 15 + (t[i] or 0) end
    return score, cat
end

--- Name key of a score for the screen: 0..8 as above, 9 = royal flush.
function H.Kind(score, cat)
    if cat == 8 and (score // 50625) % 15 == 14 then return 9 end
    return cat
end

--- Pots from what each player put in this hand.
--- list: { { id, total, folded }, ... } (every player dealt in, folded ones too).
--- The part of the biggest bet nobody matched goes back first: refund = { id, amount } or nil.
--- Returns pots { { amount, eligible = { id, ... } }, ... } (main pot first), refund.
function H.BuildPots(list)
    local left = {}
    for i, p in ipairs(list) do left[i] = p.total end

    local top, second, topI = -1, -1, nil
    for i, v in ipairs(left) do
        if v > top then
            second, top, topI = top, v, i
        elseif v > second then
            second = v
        end
    end
    local refund
    if topI and second >= 0 and top > second then
        refund = { id = list[topI].id, amount = top - second }
        left[topI] = second
    end

    local pots = {}
    while true do
        -- the next level: the smallest amount still in front of a player who has not folded
        local level
        for i, p in ipairs(list) do
            if not p.folded and left[i] > 0 and (not level or left[i] < level) then level = left[i] end
        end
        if not level then break end
        local pot = { amount = 0, eligible = {} }
        for i, p in ipairs(list) do
            local take = math.min(left[i], level)
            if take > 0 then
                pot.amount = pot.amount + take
                left[i] = left[i] - take
                if not p.folded and take == level then pot.eligible[#pot.eligible + 1] = p.id end
            end
        end
        pots[#pots + 1] = pot
    end
    -- money from folded players above every live player's total joins the last pot
    local rest = 0
    for i in ipairs(list) do rest = rest + left[i] end
    if rest > 0 then
        if #pots > 0 then
            pots[#pots].amount = pots[#pots].amount + rest
        else
            pots[1] = { amount = rest, eligible = {} }
        end
    end
    return pots, refund
end

--- Splits `amount` between `winners` (ids in pay order: first seat left of the button first).
--- Equal shares; the odd cents go one each to the first winners. → { [id] = share }
function H.Split(amount, winners)
    local n = #winners
    local out = {}
    if n == 0 then return out end
    local each = amount // n
    local odd = amount - each * n
    for i, id in ipairs(winners) do
        out[id] = (out[id] or 0) + each + (i <= odd and 1 or 0)
    end
    return out
end
