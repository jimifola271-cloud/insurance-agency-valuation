
(define-constant ERR_UNAUTHORIZED u401)
(define-constant ERR_VALUATION_NOT_FOUND u402)
(define-constant ERR_INVALID_METRICS u403)
(define-constant ERR_ALREADY_VALUED u404)

(define-map agency-valuations
  { agency-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    annual-revenue: uint,
    employee-count: uint,
    book-value: uint,
    goodwill-value: uint,
    market-multiplier: uint,
    final-valuation: uint,
    status: (string-ascii 20),
    created-at: uint,
    valued-at: uint
  }
)

(define-map comparable-transactions
  { agency-id: uint, transaction-id: uint }
  {
    buyer-profile: (string-ascii 100),
    transaction-multiple: uint,
    price-paid: uint,
    date-occurred: uint
  }
)

(define-map financial-analysis
  { agency-id: uint }
  {
    ebitda: uint,
    revenue-growth-rate: uint,
    profit-margin: uint,
    cash-flow: uint
  }
)

(define-data-var next-agency-id uint u1)
(define-data-var total-valuations-completed uint u0)

(define-public (initiate-valuation
  (name (string-ascii 100))
  (annual-revenue uint)
  (employee-count uint)
  (book-value uint))
  (if (and (> annual-revenue u0) (> employee-count u0) (> book-value u0))
    (let ((agency-id (var-get next-agency-id)))
      (begin
        (map-set agency-valuations
          { agency-id: agency-id }
          {
            owner: tx-sender,
            name: name,
            annual-revenue: annual-revenue,
            employee-count: employee-count,
            book-value: book-value,
            goodwill-value: u0,
            market-multiplier: u300,
            final-valuation: u0,
            status: "in-progress",
            created-at: burn-block-height,
            valued-at: u0
          }
        )
        (var-set next-agency-id (+ agency-id u1))
        (ok agency-id)
      )
    )
    (err ERR_INVALID_METRICS)
  )
)

(define-public (add-comparable-transaction
  (agency-id uint)
  (transaction-id uint)
  (buyer-profile (string-ascii 100))
  (transaction-multiple uint)
  (price-paid uint))
  (match (map-get? agency-valuations { agency-id: agency-id })
    valuation (if (is-eq (get owner valuation) tx-sender)
      (begin
        (map-set comparable-transactions
          { agency-id: agency-id, transaction-id: transaction-id }
          {
            buyer-profile: buyer-profile,
            transaction-multiple: transaction-multiple,
            price-paid: price-paid,
            date-occurred: burn-block-height
          }
        )
        (ok true)
      )
      (err ERR_UNAUTHORIZED)
    )
    (err ERR_VALUATION_NOT_FOUND)
  )
)

(define-public (submit-financial-analysis
  (agency-id uint)
  (ebitda uint)
  (revenue-growth-rate uint)
  (profit-margin uint)
  (cash-flow uint))
  (match (map-get? agency-valuations { agency-id: agency-id })
    valuation (if (is-eq (get owner valuation) tx-sender)
      (if (and (<= revenue-growth-rate u100) (<= profit-margin u100))
        (begin
          (map-set financial-analysis
            { agency-id: agency-id }
            {
              ebitda: ebitda,
              revenue-growth-rate: revenue-growth-rate,
              profit-margin: profit-margin,
              cash-flow: cash-flow
            }
          )
          (ok true)
        )
        (err ERR_INVALID_METRICS)
      )
      (err ERR_UNAUTHORIZED)
    )
    (err ERR_VALUATION_NOT_FOUND)
  )
)

(define-public (calculate-goodwill
  (agency-id uint)
  (goodwill-factor uint))
  (match (map-get? agency-valuations { agency-id: agency-id })
    valuation (if (is-eq (get owner valuation) tx-sender)
      (if (is-eq (get status valuation) "in-progress")
        (let ((calculated-goodwill (/ (* (get annual-revenue valuation) goodwill-factor) u100)))
          (begin
            (map-set agency-valuations
              { agency-id: agency-id }
              (merge valuation { goodwill-value: calculated-goodwill })
            )
            (ok calculated-goodwill)
          )
        )
        (err ERR_ALREADY_VALUED)
      )
      (err ERR_UNAUTHORIZED)
    )
    (err ERR_VALUATION_NOT_FOUND)
  )
)

(define-public (finalize-valuation
  (agency-id uint)
  (market-multiple uint))
  (match (map-get? agency-valuations { agency-id: agency-id })
    valuation (if (is-eq (get owner valuation) tx-sender)
      (if (is-eq (get status valuation) "in-progress")
        (let ((base-valuation (+ (get book-value valuation) (get goodwill-value valuation)))
              (market-adjusted (/ (* base-valuation market-multiple) u100)))
          (begin
            (map-set agency-valuations
              { agency-id: agency-id }
              (merge valuation { final-valuation: market-adjusted, status: "completed", valued-at: burn-block-height, market-multiplier: market-multiple })
            )
            (var-set total-valuations-completed (+ (var-get total-valuations-completed) u1))
            (ok market-adjusted)
          )
        )
        (err ERR_ALREADY_VALUED)
      )
      (err ERR_UNAUTHORIZED)
    )
    (err ERR_VALUATION_NOT_FOUND)
  )
)

(define-read-only (get-valuation (agency-id uint))
  (map-get? agency-valuations { agency-id: agency-id })
)

(define-read-only (get-transaction (agency-id uint) (transaction-id uint))
  (map-get? comparable-transactions { agency-id: agency-id, transaction-id: transaction-id })
)

(define-read-only (get-financial-data (agency-id uint))
  (map-get? financial-analysis { agency-id: agency-id })
)

(define-read-only (get-total-completed)
  (var-get total-valuations-completed)
)

