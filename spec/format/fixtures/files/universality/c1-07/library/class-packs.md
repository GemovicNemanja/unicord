---
unicord: 1
type: collection
id: "a9f93bbb-d634-4787-a57f-1dd2054e41c0"
name: class-packs
fields:
  studio: {kind: link, to: studios}
  purchased: {kind: date, required: true}
  credits: {kind: count, min: 1, required: true}
  price: {kind: quantity, dimension: currency, unit: USD}
  valid_months: {kind: count, min: 1, default: 6}
computed:
  expires: "add_months(purchased, valid_months)"
---
