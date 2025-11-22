;; Space Colony Builder Smart Contract

;; Error codes
(define-constant ERR-COMMANDER-ONLY (err u100))
(define-constant ERR-ASTRONAUT-EXISTS (err u101))
(define-constant ERR-ASTRONAUT-NOT-FOUND (err u102))
(define-constant ERR-INVALID-QUOTA (err u103))
(define-constant ERR-VAULT-EMPTY (err u104))
(define-constant ERR-INVALID-ALLOCATION (err u105))
(define-constant ERR-INVALID-CONSTRUCTION (err u106))
(define-constant ERR-INVALID-MISSION (err u107))

;; Data variables
(define-data-var station-commander principal tx-sender)
(define-data-var resource-vault uint u0)
(define-data-var astronaut-roster uint u0)

;; Data maps
(define-map space-astronauts
    principal
    {
        stardust-tokens: uint,
        work-shifts: uint,
        pioneer-tier: uint,
        last-shift-time: uint,
        redeemed-wages: uint,
        running-missions: uint
    }
)

(define-map colony-missions
    {astronaut: principal, mission-id: uint}
    {
        module-quota: uint,
        modules-built: uint,
        mission-expiry: uint,
        mission-accomplished: bool,
        wage-pool: uint,
        sector-name: (string-ascii 20)
    }
)

(define-map pioneer-insignias
    principal
    (list 10 (string-ascii 30))
)

;; Public functions

;; Astronaut registration
(define-public (enlist-as-astronaut)
    (let
        ((recruit tx-sender))
        (asserts! (is-none (map-get? space-astronauts recruit)) ERR-ASTRONAUT-EXISTS)
        (map-set space-astronauts
            recruit
            {
                stardust-tokens: u0,
                work-shifts: u0,
                pioneer-tier: u1,
                last-shift-time: (unwrap-panic (get-block-info? time u0)),
                redeemed-wages: u0,
                running-missions: u0
            }
        )
        (var-set astronaut-roster (+ (var-get astronaut-roster) u1))
        (ok true)
    )
)

;; Start colony mission
(define-public (begin-colony-mission (module-target uint) (expiry-time uint) (sector (string-ascii 20)))
    (let
        ((astronaut tx-sender)
         (astronaut-data (unwrap! (map-get? space-astronauts astronaut) ERR-ASTRONAUT-NOT-FOUND))
         (mission-id (+ (get running-missions astronaut-data) u1)))
        
        (asserts! (> module-target u0) ERR-INVALID-QUOTA)
        (asserts! (> expiry-time (unwrap-panic (get-block-info? time u0))) ERR-INVALID-QUOTA)
        (asserts! (<= (len sector) u20) ERR-INVALID-QUOTA)
        
        (map-set colony-missions
            {astronaut: astronaut, mission-id: mission-id}
            {
                module-quota: module-target,
                modules-built: u0,
                mission-expiry: expiry-time,
                mission-accomplished: false,
                wage-pool: (determine-module-wage module-target),
                sector-name: sector
            }
        )
        
        (map-set space-astronauts
            astronaut
            (merge astronaut-data {running-missions: mission-id})
        )
        (ok mission-id)
    )
)

;; Log construction activity
(define-public (submit-module-progress (mission-id uint) (modules-count uint))
    (let
        ((astronaut tx-sender)
         (astronaut-data (unwrap! (map-get? space-astronauts astronaut) ERR-ASTRONAUT-NOT-FOUND)))
        
        (asserts! (> modules-count u0) ERR-INVALID-CONSTRUCTION)
        (asserts! (<= mission-id (get running-missions astronaut-data)) ERR-INVALID-MISSION)
        
        (let
            ((mission-data (unwrap! (map-get? colony-missions {astronaut: astronaut, mission-id: mission-id}) ERR-INVALID-MISSION))
             (timestamp (unwrap-panic (get-block-info? time u0))))
            
            (asserts! (not (get mission-accomplished mission-data)) ERR-INVALID-QUOTA)
            (asserts! (<= timestamp (get mission-expiry mission-data)) ERR-INVALID-QUOTA)
            
            (let
                ((total-built (+ (get modules-built mission-data) modules-count))
                 (quota-met (>= total-built (get module-quota mission-data)))
                 (tokens-gained (determine-stardust-tokens modules-count))
                 (updated-tokens (+ (get stardust-tokens astronaut-data) tokens-gained)))
                
                ;; Update mission
                (map-set colony-missions
                    {astronaut: astronaut, mission-id: mission-id}
                    (merge mission-data {
                        modules-built: total-built,
                        mission-accomplished: quota-met
                    })
                )
                
                ;; Update astronaut
                (map-set space-astronauts
                    astronaut
                    (merge astronaut-data {
                        stardust-tokens: updated-tokens,
                        work-shifts: (+ (get work-shifts astronaut-data) u1),
                        last-shift-time: timestamp,
                        pioneer-tier: (determine-pioneer-tier updated-tokens)
                    })
                )
                
                ;; Award insignia if quota met
                (begin
                    (if quota-met
                        (grant-pioneer-insignia astronaut (get sector-name mission-data))
                        true
                    )
                    
                    (ok {
                        built: total-built,
                        accomplished: quota-met,
                        tokens: updated-tokens
                    })
                )
            )
        )
    )
)

;; Claim mission wages
(define-public (redeem-mission-wages (mission-id uint))
    (let
        ((astronaut tx-sender)
         (astronaut-data (unwrap! (map-get? space-astronauts astronaut) ERR-ASTRONAUT-NOT-FOUND)))
        
        (asserts! (<= mission-id (get running-missions astronaut-data)) ERR-INVALID-MISSION)
        
        (let
            ((mission-data (unwrap! (map-get? colony-missions {astronaut: astronaut, mission-id: mission-id}) ERR-INVALID-MISSION)))
            
            (asserts! (get mission-accomplished mission-data) ERR-INVALID-QUOTA)
            (asserts! (>= (var-get resource-vault) (get wage-pool mission-data)) ERR-VAULT-EMPTY)
            
            ;; Transfer wages
            (var-set resource-vault (- (var-get resource-vault) (get wage-pool mission-data)))
            (map-set space-astronauts
                astronaut
                (merge astronaut-data {
                    redeemed-wages: (+ (get redeemed-wages astronaut-data) (get wage-pool mission-data))
                })
            )
            
            (ok (get wage-pool mission-data))
        )
    )
)

;; Private functions

(define-private (determine-module-wage (module-target uint))
    (let
        ((wage-multiplier u100))
        (* wage-multiplier (/ module-target u100))
    )
)

(define-private (determine-stardust-tokens (modules-count uint))
    (* modules-count u10)
)

(define-private (determine-pioneer-tier (total-tokens uint))
    (+ u1 (/ total-tokens u1000))
)

(define-private (grant-pioneer-insignia (astronaut principal) (insignia-name (string-ascii 30)))
    (let
        ((current-insignias (default-to (list) (map-get? pioneer-insignias astronaut))))
        (map-set pioneer-insignias
            astronaut
            (unwrap-panic (as-max-len? (append current-insignias insignia-name) u10))
        )
    )
)

;; Read-only functions

(define-read-only (get-astronaut-record (astronaut principal))
    (map-get? space-astronauts astronaut)
)

(define-read-only (get-mission-details (astronaut principal) (mission-id uint))
    (map-get? colony-missions {astronaut: astronaut, mission-id: mission-id})
)

(define-read-only (get-astronaut-insignias (astronaut principal))
    (map-get? pioneer-insignias astronaut)
)

(define-read-only (get-colony-statistics)
    {
        enlisted-astronauts: (var-get astronaut-roster),
        vault-reserves: (var-get resource-vault)
    }
)

;; Administrative functions

(define-public (replenish-resource-vault (amount uint))
    (begin
        (asserts! (is-eq tx-sender (var-get station-commander)) ERR-COMMANDER-ONLY)
        (asserts! (> amount u0) ERR-INVALID-ALLOCATION)
        (var-set resource-vault (+ (var-get resource-vault) amount))
        (ok true)
    )
)

(define-public (appoint-new-commander (new-commander principal))
    (begin
        (asserts! (is-eq tx-sender (var-get station-commander)) ERR-COMMANDER-ONLY)
        (asserts! (not (is-eq new-commander (var-get station-commander))) ERR-COMMANDER-ONLY)
        (var-set station-commander new-commander)
        (ok true)
    )
)