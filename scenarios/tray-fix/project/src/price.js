const PLANS = {
  free: { perSeat: 0 },
  plus: { perSeat: 8 },
  team: { perSeat: 12 },
};

/** What an account pays each month, in dollars. */
export function monthlyPrice(account) {
  return PLANS[account.plan].perSeat * account.seats;
}

/** A year costs as much as ten months. */
export function yearlyPrice(account) {
  return monthlyPrice(account) * 10;
}
