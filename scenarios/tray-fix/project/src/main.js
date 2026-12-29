import { monthlyPrice, yearlyPrice } from "./price.js";

for (const account of [{ plan: "free", seats: 1 }, { plan: "plus", seats: 2 }, { plan: "team", seats: 5 }]) {
  console.log(`${account.plan}: $${monthlyPrice(account)} a month, $${yearlyPrice(account)} a year`);
}
