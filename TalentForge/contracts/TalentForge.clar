;; TalentForge - Decentralized Creator Patronage System
;; A smart contract for supporting creative projects through patron funding

;; Constants
(define-constant forge-operator tx-sender)
(define-constant err-operator-only (err u100))
(define-constant err-project-not-found (err u101))
(define-constant err-project-exists (err u102))
(define-constant err-patronage-ended (err u103))
(define-constant err-patronage-ongoing (err u104))
(define-constant err-quota-not-met (err u105))
(define-constant err-invalid-parameter (err u106))
(define-constant err-access-denied (err u107))
(define-constant err-already-distributed (err u108))
(define-constant err-no-patronage (err u109))

;; Data Variables
(define-data-var project-index uint u0)
(define-data-var forge-fee uint u250) ;; 2.5% fee (250/10000)

;; Data Maps
(define-map projects
  uint
  {
    artist: principal,
    project-name: (string-ascii 100),
    manifesto: (string-ascii 500),
    funding-quota: uint,
    funds-gathered: uint,
    cutoff-block: uint,
    live: bool,
    distributed: bool
  }
)

(define-map patronages
  {project-id: uint, patron: principal}
  uint
)

(define-map project-patrons
  {project-id: uint, patron: principal}
  bool
)

;; Read-only functions
(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-patronage (project-id uint) (patron principal))
  (default-to u0 (map-get? patronages {project-id: project-id, patron: patron}))
)

(define-read-only (get-project-index)
  (var-get project-index)
)

(define-read-only (get-forge-fee)
  (var-get forge-fee)
)

(define-read-only (is-project-funded (project-id uint))
  (match (map-get? projects project-id)
    project (>= (get funds-gathered project) (get funding-quota project))
    false
  )
)

(define-read-only (is-patronage-closed (project-id uint))
  (match (map-get? projects project-id)
    project (>= stacks-block-height (get cutoff-block project))
    false
  )
)

;; Public functions
(define-public (forge-project (project-name (string-ascii 100)) (manifesto (string-ascii 500)) (funding-quota uint) (patronage-period uint))
  (let
    (
      (project-id (var-get project-index))
      (cutoff-block (+ stacks-block-height patronage-period))
    )
    (asserts! (> funding-quota u0) err-invalid-parameter)
    (asserts! (> patronage-period u0) err-invalid-parameter)
    
    (map-set projects project-id
      {
        artist: tx-sender,
        project-name: project-name,
        manifesto: manifesto,
        funding-quota: funding-quota,
        funds-gathered: u0,
        cutoff-block: cutoff-block,
        live: true,
        distributed: false
      }
    )
    
    (var-set project-index (+ project-id u1))
    (ok project-id)
  )
)

(define-public (become-patron (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-project-not-found))
      (existing-patronage (get-patronage project-id tx-sender))
    )
    (asserts! (get live project) err-patronage-ended)
    (asserts! (< stacks-block-height (get cutoff-block project)) err-patronage-ended)
    (asserts! (> amount u0) err-invalid-parameter)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set patronages
      {project-id: project-id, patron: tx-sender}
      (+ existing-patronage amount)
    )
    
    (map-set project-patrons
      {project-id: project-id, patron: tx-sender}
      true
    )
    
    (map-set projects project-id
      (merge project {funds-gathered: (+ (get funds-gathered project) amount)})
    )
    
    (ok true)
  )
)

(define-public (distribute-funds (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-project-not-found))
      (gathered-total (get funds-gathered project))
      (fee-cut (/ (* gathered-total (var-get forge-fee)) u10000))
      (artist-payment (- gathered-total fee-cut))
    )
    (asserts! (is-eq tx-sender (get artist project)) err-access-denied)
    (asserts! (>= stacks-block-height (get cutoff-block project)) err-patronage-ongoing)
    (asserts! (>= gathered-total (get funding-quota project)) err-quota-not-met)
    (asserts! (not (get distributed project)) err-already-distributed)
    
    (try! (as-contract (stx-transfer? artist-payment tx-sender (get artist project))))
    (try! (as-contract (stx-transfer? fee-cut tx-sender forge-operator)))
    
    (map-set projects project-id
      (merge project {distributed: true, live: false})
    )
    
    (ok artist-payment)
  )
)

(define-public (retrieve-patronage (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-project-not-found))
      (patron-amount (get-patronage project-id tx-sender))
    )
    (asserts! (>= stacks-block-height (get cutoff-block project)) err-patronage-ongoing)
    (asserts! (< (get funds-gathered project) (get funding-quota project)) err-quota-not-met)
    (asserts! (> patron-amount u0) err-no-patronage)
    
    (try! (as-contract (stx-transfer? patron-amount tx-sender tx-sender)))
    
    (map-set patronages
      {project-id: project-id, patron: tx-sender}
      u0
    )
    
    (ok patron-amount)
  )
)

(define-public (terminate-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-project-not-found))
    )
    (asserts! (is-eq tx-sender (get artist project)) err-access-denied)
    (asserts! (get live project) err-patronage-ended)
    
    (map-set projects project-id
      (merge project {live: false})
    )
    
    (ok true)
  )
)

(define-public (update-forge-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender forge-operator) err-operator-only)
    (asserts! (<= new-fee u1000) err-invalid-parameter) ;; Max 10% fee
    (var-set forge-fee new-fee)
    (ok true)
  )
)