;; fair-trade-verification
;; A comprehensive smart contract for managing fair trade certification and compliance monitoring
;; with producer welfare standards, supply chain transparency, and premium distribution

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-EXPIRED (err u105))
(define-constant ERR-UNAUTHORIZED (err u106))
(define-constant ERR-INVALID-STATUS (err u107))
(define-constant MIN-PREMIUM-PERCENTAGE u10) ;; 10% minimum premium
(define-constant CERTIFICATION-VALIDITY-PERIOD u8760) ;; blocks (~1 year)

;; data vars
(define-data-var total-certifications uint u0)
(define-data-var total-products-certified uint u0)
(define-data-var total-premium-distributed uint u0)
(define-data-var certification-fee uint u1000000) ;; 1 STX in microSTX

;; data maps
(define-map certifications principal {
  id: uint,
  producer-id: principal,
  certification-date: uint,
  expiry-date: uint,
  status: (string-ascii 20), ;; "active", "expired", "suspended"
  compliance-score: uint, ;; 0-100
  premium-rate: uint, ;; percentage above market price
  total-premium-paid: uint
})

(define-map producers principal {
  name: (string-utf8 100),
  location: (string-utf8 100),
  registration-date: uint,
  welfare-standards-met: bool,
  community-investment: uint,
  products-certified: uint,
  total-earnings: uint,
  cooperative-member: bool
})

(define-map products uint {
  producer: principal,
  product-name: (string-utf8 50),
  certification-id: principal,
  origin-date: uint,
  supply-chain-stages: uint,
  authenticity-verified: bool,
  fair-price: uint,
  market-price: uint,
  premium-amount: uint
})

(define-map supply-chain-tracking uint {
  product-id: uint,
  stage: uint,
  location: (string-utf8 100),
  timestamp: uint,
  verified-by: principal,
  compliance-check: bool
})

(define-map compliance-monitoring principal {
  last-audit-date: uint,
  next-audit-due: uint,
  violations: uint,
  improvement-actions: uint,
  welfare-score: uint, ;; 0-100
  environmental-score: uint, ;; 0-100
  transparency-score: uint ;; 0-100
})

;; public functions

;; Register a new producer in the fair trade system
(define-public (register-producer (producer-address principal) 
                                  (name (string-utf8 100)) 
                                  (location (string-utf8 100))
                                  (is-cooperative-member bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (is-none (map-get? producers producer-address)) ERR-ALREADY-EXISTS)
    
    (map-set producers producer-address {
      name: name,
      location: location,
      registration-date: stacks-block-height,
      welfare-standards-met: false,
      community-investment: u0,
      products-certified: u0,
      total-earnings: u0,
      cooperative-member: is-cooperative-member
    })
    
    ;; Initialize compliance monitoring
    (map-set compliance-monitoring producer-address {
      last-audit-date: u0,
      next-audit-due: (+ stacks-block-height u2160), ;; ~3 months
      violations: u0,
      improvement-actions: u0,
      welfare-score: u50,
      environmental-score: u50,
      transparency-score: u50
    })
    
    (ok producer-address)
  )
)

;; Issue fair trade certification to a producer
(define-public (issue-certification (producer-address principal) 
                                   (premium-rate uint)
                                   (compliance-score uint))
  (let (
    (certification-id (+ (var-get total-certifications) u1))
    (producer (unwrap! (map-get? producers producer-address) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (>= premium-rate MIN-PREMIUM-PERCENTAGE) ERR-INVALID-AMOUNT)
    (asserts! (<= compliance-score u100) ERR-INVALID-AMOUNT)
    (asserts! (is-none (map-get? certifications producer-address)) ERR-ALREADY-EXISTS)
    
    ;; Create certification record
    (map-set certifications producer-address {
      id: certification-id,
      producer-id: producer-address,
      certification-date: stacks-block-height,
      expiry-date: (+ stacks-block-height CERTIFICATION-VALIDITY-PERIOD),
      status: "active",
      compliance-score: compliance-score,
      premium-rate: premium-rate,
      total-premium-paid: u0
    })
    
    ;; Update producer welfare standards
    (map-set producers producer-address
      (merge producer { welfare-standards-met: true })
    )
    
    (var-set total-certifications certification-id)
    (ok certification-id)
  )
)

;; Certify a product with fair trade standards
(define-public (certify-product (producer-address principal)
                               (product-name (string-utf8 50))
                               (fair-price uint)
                               (market-price uint))
  (let (
    (product-id (+ (var-get total-products-certified) u1))
    (certification (unwrap! (map-get? certifications producer-address) ERR-NOT-FOUND))
    (producer (unwrap! (map-get? producers producer-address) ERR-NOT-FOUND))
    (premium-amount (/ (* (- fair-price market-price) u100) fair-price))
  )
    (asserts! (is-eq (get status certification) "active") ERR-INVALID-STATUS)
    (asserts! (< stacks-block-height (get expiry-date certification)) ERR-EXPIRED)
    (asserts! (> fair-price market-price) ERR-INVALID-AMOUNT)
    
    ;; Create product record
    (map-set products product-id {
      producer: producer-address,
      product-name: product-name,
      certification-id: producer-address,
      origin-date: stacks-block-height,
      supply-chain-stages: u1,
      authenticity-verified: true,
      fair-price: fair-price,
      market-price: market-price,
      premium-amount: premium-amount
    })
    
    ;; Initialize supply chain tracking
    (map-set supply-chain-tracking product-id {
      product-id: product-id,
      stage: u1,
      location: (get location producer),
      timestamp: stacks-block-height,
      verified-by: tx-sender,
      compliance-check: true
    })
    
    ;; Update counters
    (map-set producers producer-address
      (merge producer { products-certified: (+ (get products-certified producer) u1) })
    )
    
    (var-set total-products-certified product-id)
    (ok product-id)
  )
)

;; Distribute premium payment to producer
(define-public (distribute-premium (producer-address principal) 
                                  (amount uint))
  (let (
    (certification (unwrap! (map-get? certifications producer-address) ERR-NOT-FOUND))
    (producer (unwrap! (map-get? producers producer-address) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get status certification) "active") ERR-INVALID-STATUS)
    
    ;; Update certification premium total
    (map-set certifications producer-address
      (merge certification { total-premium-paid: (+ (get total-premium-paid certification) amount) })
    )
    
    ;; Update producer earnings
    (map-set producers producer-address
      (merge producer { total-earnings: (+ (get total-earnings producer) amount) })
    )
    
    (var-set total-premium-distributed (+ (var-get total-premium-distributed) amount))
    (ok amount)
  )
)

;; Update compliance monitoring for a producer
(define-public (update-compliance (producer-address principal)
                                 (welfare-score uint)
                                 (environmental-score uint)
                                 (transparency-score uint)
                                 (violations uint))
  (let (
    (compliance (unwrap! (map-get? compliance-monitoring producer-address) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (and (<= welfare-score u100) (<= environmental-score u100) (<= transparency-score u100)) ERR-INVALID-AMOUNT)
    
    (map-set compliance-monitoring producer-address {
      last-audit-date: stacks-block-height,
      next-audit-due: (+ stacks-block-height u2160), ;; ~3 months
      violations: violations,
      improvement-actions: (get improvement-actions compliance),
      welfare-score: welfare-score,
      environmental-score: environmental-score,
      transparency-score: transparency-score
    })
    
    ;; Update certification compliance score
    (match (map-get? certifications producer-address)
      certification 
      (let ((overall-score (/ (+ welfare-score environmental-score transparency-score) u3)))
        (map-set certifications producer-address
          (merge certification { compliance-score: overall-score })
        )
      )
      false
    )
    
    (ok true)
  )
)

;; Verify product authenticity in supply chain
(define-public (verify-supply-chain-stage (product-id uint)
                                         (stage uint)
                                         (location (string-utf8 100)))
  (let (
    (product (unwrap! (map-get? products product-id) ERR-NOT-FOUND))
    (current-stage (get supply-chain-stages product))
  )
    (asserts! (is-eq stage (+ current-stage u1)) ERR-INVALID-AMOUNT)
    
    ;; Add new supply chain stage
    (map-set supply-chain-tracking (+ (* product-id u1000) stage) {
      product-id: product-id,
      stage: stage,
      location: location,
      timestamp: stacks-block-height,
      verified-by: tx-sender,
      compliance-check: true
    })
    
    ;; Update product supply chain stages
    (map-set products product-id
      (merge product { supply-chain-stages: stage })
    )
    
    (ok stage)
  )
)

;; read only functions

;; Get certification details for a producer
(define-read-only (get-certification (producer-address principal))
  (map-get? certifications producer-address)
)

;; Get producer information
(define-read-only (get-producer (producer-address principal))
  (map-get? producers producer-address)
)

;; Get product details
(define-read-only (get-product (product-id uint))
  (map-get? products product-id)
)

;; Get compliance monitoring status
(define-read-only (get-compliance-status (producer-address principal))
  (map-get? compliance-monitoring producer-address)
)

;; Get supply chain tracking for a specific stage
(define-read-only (get-supply-chain-stage (product-id uint) (stage uint))
  (map-get? supply-chain-tracking (+ (* product-id u1000) stage))
)

;; Check if certification is active and valid
(define-read-only (is-certification-valid (producer-address principal))
  (match (map-get? certifications producer-address)
    certification
    (and 
      (is-eq (get status certification) "active")
      (< stacks-block-height (get expiry-date certification))
    )
    false
  )
)

;; Get total statistics
(define-read-only (get-platform-stats)
  {
    total-certifications: (var-get total-certifications),
    total-products-certified: (var-get total-products-certified),
    total-premium-distributed: (var-get total-premium-distributed),
    certification-fee: (var-get certification-fee)
  }
)

;; private functions

;; Calculate overall compliance score
(define-private (calculate-compliance-score (welfare uint) (environmental uint) (transparency uint))
  (/ (+ welfare environmental transparency) u3)
)

