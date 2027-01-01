/**
 * Writes what opening_hours.js says about every distinct string in the pharmacy data, for every day
 * from 28 December 2026 to 9 January 2028. The Swift tests compare the app's own parser with it.
 * Run through update-data.sh, which sets TZ.
 */
import { readFileSync, writeFileSync } from 'node:fs'
import OpeningHours from 'opening_hours'

const root = new URL('..', import.meta.url)
const { pharmacies } = JSON.parse(readFileSync(new URL('App/Data/pharmacies.json', root), 'utf8'))
const strings = [...new Set(pharmacies.flatMap((p) => p.hours ?? []))].sort()
// Syntax that today's data doesn't use together, to test the parser a little beyond it.
strings.push('Mo-Su,PH 08:00-02:00', 'Fr-Mo 10:00-16:00', 'Mo-Fr 09:00-12:00,13:00-17:00; We off', 'Dec-Feb 10:00-14:00; Mar 1 12:00-13:00')

const first = new Date(2026, 11, 28)
const dayCount = 378
const country = { address: { country_code: 'fi', state: '' } }
const dayAt = (i) => new Date(first.getFullYear(), first.getMonth(), first.getDate() + i)
const minute = (date, start, end) => (date >= end ? 1440 : date <= start ? 0 : date.getHours() * 60 + date.getMinutes())

const expected = strings.map((value) => {
  const hours = new OpeningHours(value, country)
  // Each distinct day is stored once: "540-1020" is open 9 to 17, "?540-1020" is not certain.
  const kinds = []
  const days = Array.from({ length: dayCount }, (_, i) => {
    const [start, end] = [dayAt(i), dayAt(i + 1)]
    const text = hours
      .getOpenIntervals(start, end)
      .map(([from, to, unknown]) => `${unknown ? '?' : ''}${minute(from, start, end)}-${minute(to, start, end)}`)
      .join(',')
    if (!kinds.includes(text)) kinds.push(text)
    return kinds.indexOf(text)
  })
  return { value, kinds, days: days.join('') }
})
if (expected.some((e) => e.kinds.length > 10)) throw new Error('More than ten kinds of day: one digit per day is not enough.')

const lines = expected.map((e) => JSON.stringify(e)).join(',\n')
writeFileSync(
  new URL('Core/Tests/PharmacyCoreTests/Fixtures/expected-hours.json', root),
  `{"firstDay":"2026-12-28","dayCount":${dayCount},"expected":[\n${lines}\n]}\n`,
)
console.log(`${strings.length} strings, ${dayCount} days each`)
