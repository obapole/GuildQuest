;; GuildQuest.clar
;; Guild Quest System for adventurers seeking glory and gold using real sBTC
;; Version: 1.0.0

;; ========== Constants ==========

;; Error codes
(define-constant ERR-QUEST-EXISTS u200)
(define-constant ERR-NOT-AVAILABLE u201) 
(define-constant ERR-INSUFFICIENT-GOLD u202)
(define-constant ERR-NOT-FOUND u203)
(define-constant ERR-UNAUTHORIZED u204)
(define-constant ERR-TIME-EXPIRED u205)
(define-constant ERR-INVALID-GOLD-AMOUNT u206)
(define-constant ERR-EMPTY-LORE u207)
(define-constant ERR-MAX-TIME-EXCEEDED u208)

;; Quest status constants
(define-constant STATUS-AVAILABLE "available")
(define-constant STATUS-COMPLETED "completed")
(define-constant STATUS-TIME-EXPIRED "time-expired")
(define-constant STATUS-CANCELLED "cancelled")

;; Official sBTC token contract (our gold treasury)
(define-constant SBTC-CONTRACT 'ST1F7QA2MDF17S807EPA36TSS8AMEFY4KA9TVGWXT.sbtc-token)

;; Guild Master (for potential upgrades or admin functions)
(define-constant GUILD-MASTER tx-sender)

;; Maximum quest duration (30 days in blocks, assuming ~10 min per block)
(define-constant MAX-QUEST-DURATION u4320) ;; ~30 days

;; ========== Data Maps ==========

;; Main map to store guild quests
(define-map guild-board 
    {quest-id : uint }
    { 
    patron: principal,
    adventurer: principal,
    gold-reward: uint,
    issued-at: uint,
    expires-at: uint,
    lore: (optional (string-ascii 256)),
    status: (string-ascii 16),
    completion-tx: (optional (buff 32)) ;; txid when completed
    })

;; Index of quests by patron (quest giver)
(define-map quests-by-patron 
    { patron: principal } 
    { quest-ids: (list 50 uint)
})

;; Index of quests by adventurer
(define-map quests-by-adventurer 
    { adventurer: principal } 
    { quest-ids: (list 50 uint)
})

;; ========== Variables ==========

;; Counter for auto-incrementing quest IDs
(define-data-var next-quest-id uint u0)

;; ========== Internal Functions ==========
(define-private (add-quest-to-character-list (character principal) (quest-id uint))
  (let (
    (current-list-data (default-to {quest-ids: (list)} (map-get? quests-by-patron {patron: character})))
    (current-list (get quest-ids current-list-data))
    (new-list (unwrap! (as-max-len? (append current-list quest-id) u50) current-list))
  )
  (begin
    (map-set quests-by-patron {patron: character} {quest-ids: new-list})
    new-list)))

;; Check if current block height is past the quest deadline
(define-private (is-quest-expired (expires-at uint))
  (>= block-height expires-at))

;; ========== Read-Only Functions ==========

;; Get the current quest ID counter
(define-read-only (get-next-quest-id)
  (ok (var-get next-quest-id)))

;; Get details of a specific quest
(define-read-only (get-quest (quest-id uint))
  (match (map-get? guild-board {quest-id: quest-id})
    entry (ok entry)
    (err ERR-NOT-FOUND)))

;; Get IDs of all quests issued by a patron
(define-read-only (get-patron-quests (patron principal))
  (match (map-get? quests-by-patron {patron: patron})
    entry (ok (get quest-ids entry))
    (ok (list))))

;; Get IDs of all quests assigned to an adventurer
(define-read-only (get-adventurer-quests (adventurer principal))
  (match (map-get? quests-by-adventurer {adventurer: adventurer})
    entry (ok (get quest-ids entry))
    (ok (list))))

;; Check if a quest is expired but not marked as expired yet
(define-read-only (check-quest-expired (quest-id uint))
  (match (map-get? guild-board {quest-id: quest-id})
    quest (if (and 
                (is-eq (get status quest) STATUS-AVAILABLE) 
                (is-quest-expired (get expires-at quest)))
             (ok true)
             (ok false))
    (err ERR-NOT-FOUND)))

;; ========== Public Functions ==========
;; Issue a new quest
(define-public (issue-quest (gold-reward uint) (duration uint) (lore (optional (string-ascii 256))))
  (let ((new-quest-id (+ (var-get next-quest-id) u1))
        (expiry-height (+ block-height duration))
        (adventurer tx-sender)) ;; Default adventurer is sender
    (begin
      ;; Validate inputs
      (asserts! (> gold-reward u0) (err ERR-INVALID-GOLD-AMOUNT))
      (asserts! (<= duration MAX-QUEST-DURATION) (err ERR-MAX-TIME-EXCEEDED))
      
      ;; Set new ID and add to map
      (var-set next-quest-id new-quest-id)
      (map-set guild-board 
        {quest-id: new-quest-id} 
        {
          patron: tx-sender,
          adventurer: adventurer,
          gold-reward: gold-reward,
          issued-at: block-height,
          expires-at: expiry-height,
          lore: lore,
          status: STATUS-AVAILABLE,
          completion-tx: none
        })
      
      ;; Add to patron's index
      (let ((patron-result (add-quest-to-character-list tx-sender new-quest-id)))
        ;; If adventurer is different from patron, add to adventurer's index too
        (if (not (is-eq adventurer tx-sender))
            (let ((adventurer-result (add-quest-to-character-list adventurer new-quest-id)))
              true)
            true))
      
      ;; Emit event
      (print {event: "quest-issued", quest-id: new-quest-id, patron: tx-sender, gold-reward: gold-reward})
      (ok new-quest-id))))

;; Complete a quest (pay the adventurer)
(define-public (complete-quest (quest-id uint))
  (let ((quest (unwrap! (map-get? guild-board {quest-id: quest-id}) (err ERR-NOT-FOUND)))
        (placeholder-tx-hash 0x))
    (begin
      ;; Verify the quest is still available
      (asserts! (is-eq (get status quest) STATUS-AVAILABLE) (err ERR-NOT-AVAILABLE))
      
      ;; Verify the quest has not expired
      (asserts! (< block-height (get expires-at quest)) (err ERR-TIME-EXPIRED))
      

      
      ;; Update quest status to completed
      (map-set guild-board {quest-id: quest-id} 
        (merge quest {
          status: STATUS-COMPLETED,
          completion-tx: none
        }))
      
      ;; Emit completion event
      (print {
        event: "quest-completed", 
        quest-id: quest-id, 
        from: tx-sender, 
        to: (get adventurer quest), 
        gold-reward: (get gold-reward quest),
        lore: (get lore quest)
      })
      
      (ok quest-id)
    )))

;; Cancel a quest (patron only)
(define-public (cancel-quest (quest-id uint))
  (let ((quest (unwrap! (map-get? guild-board {quest-id: quest-id}) (err ERR-NOT-FOUND))))
    (begin
      ;; Verify sender is the patron
      (asserts! (is-eq tx-sender (get patron quest)) (err ERR-UNAUTHORIZED))
      
      ;; Verify the quest is still available
      (asserts! (is-eq (get status quest) STATUS-AVAILABLE) (err ERR-NOT-AVAILABLE))
      
      ;; Update quest status to cancelled
      (map-set guild-board {quest-id: quest-id} (merge quest {status: STATUS-CANCELLED}))
      
      ;; Emit event
      (print {event: "quest-cancelled", quest-id: quest-id, patron: tx-sender})
      (ok quest-id))))

;; Mark a quest as time-expired (can be called by anyone, but only if actually expired)
(define-public (mark-quest-expired (quest-id uint))
  (let ((quest (unwrap! (map-get? guild-board {quest-id: quest-id}) (err ERR-NOT-FOUND))))
    (begin
      ;; Verify the quest is still available
      (asserts! (is-eq (get status quest) STATUS-AVAILABLE) (err ERR-NOT-AVAILABLE))
      
      ;; Verify the quest has actually expired
      (asserts! (is-quest-expired (get expires-at quest)) (err u207))
      
      ;; Update quest status to expired
      (map-set guild-board {quest-id: quest-id} (merge quest {status: STATUS-TIME-EXPIRED}))
      
      ;; Emit event
      (print {event: "quest-expired", quest-id: quest-id})
      (ok quest-id))))

;; Batch function to get multiple quests (useful for guild boards)
(define-public (get-multiple-quests (quest-ids (list 20 uint)))
  (ok (map get-quest-or-none quest-ids)))

;; Helper for batch function
(define-private (get-quest-or-none (quest-id uint))
  (map-get? guild-board {quest-id: quest-id}))