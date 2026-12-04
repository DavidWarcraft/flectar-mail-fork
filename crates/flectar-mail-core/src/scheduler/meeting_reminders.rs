//! Device-local reminders for the occurrences displayed by the calendar.

use crate::db::{Db, repo};
use crate::error::Result;
use crate::events::{CoreEvent, EventBus};
use rusqlite::{Connection, params};

const MINUTE_MS: i64 = 60_000;

fn due_lead(starts_at: i64, now: i64, leads: &[i64]) -> Option<i64> {
    let remaining = starts_at - now;
    if remaining <= 0 {
        return None;
    }
    leads
        .iter()
        .copied()
        .filter(|&lead| remaining <= lead * MINUTE_MS)
        .min()
}

// Use a namespaced key in the existing device-local settings store, so the
// fork doesn't consume an upstream calendar schema version.
fn claim(
    conn: &Connection,
    event_id: i64,
    uid: &str,
    starts_at: i64,
    lead: i64,
    now: i64,
) -> Result<bool> {
    let recorded = conn.execute(
        "INSERT INTO app_settings(key, value) VALUES (?1, ?2) ON CONFLICT(key) DO NOTHING",
        params![
            format!("calendar-reminder:{event_id}:{starts_at}:{lead}:{uid}"),
            starts_at.to_string()
        ],
    )? != 0;
    if recorded {
        conn.execute(
            "DELETE FROM app_settings WHERE key GLOB 'calendar-reminder:*' AND CAST(value AS INTEGER) <= ?1",
            [now],
        )?;
    }
    Ok(recorded)
}

pub(super) async fn dispatch(db: &Db, calendar_db: &Db, bus: &EventBus, now: i64) -> Result<()> {
    let config = db
        .read(|conn| Ok(repo::settings::get(conn)?.calendar_reminders()))
        .await?;
    let Some(&longest) = config.leads_minutes.last() else {
        return Ok(());
    };

    let events =
        crate::calendar_events_in_range(db, calendar_db, now, now + longest * MINUTE_MS + 1)
            .await?;
    for event in events {
        if event.all_day
            || matches!(event.status.as_deref(), Some("CANCELLED"))
            || matches!(event.rsvp_status.as_deref(), Some("DECLINED"))
            || (event.message_id.is_some()
                && event.calendar_id.is_none()
                && !event.is_local
                && event.rsvp_status.is_none())
            || !crate::reminds(&event)
        {
            continue;
        }
        let occurrence_start = event.starts_at;
        let Some(lead) = due_lead(occurrence_start, now, &config.leads_minutes) else {
            continue;
        };
        let id = event.id;
        let Some((uid, _)) = calendar_db
            .read(move |conn| repo::calendar::uid_and_sequence(conn, id))
            .await?
        else {
            continue;
        };
        let is_new = db
            .write(move |conn| {
                let tx = conn.transaction()?;
                let is_new = claim(&tx, id, &uid, occurrence_start, lead, now)?;
                tx.commit()?;
                Ok(is_new)
            })
            .await?;
        if is_new {
            bus.emit(CoreEvent::EventReminder {
                event: Box::new(event),
                occurrence_start,
                sound: config.sound.clone(),
            });
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn saved_reminders_above_an_hour_are_disabled() {
        use crate::models::{MeetingReminders, Settings};

        let settings = Settings {
            meeting_reminders: Some(MeetingReminders {
                leads_minutes: vec![30, 60, 120, 720, 1440],
                ..MeetingReminders::default()
            }),
            ..Settings::default()
        };
        assert_eq!(settings.calendar_reminders().leads_minutes, [30, 60]);

        let legacy = Settings {
            meeting_notify_lead_minutes: 120,
            ..Settings::default()
        };
        assert!(legacy.calendar_reminders().leads_minutes.is_empty());
    }

    #[test]
    fn only_the_most_recent_due_offset_fires_after_reopening() {
        let starts_at = 120 * 60_000;
        let leads = [60, 30, 15];
        assert_eq!(due_lead(starts_at, starts_at - 61 * 60_000, &leads), None);
        assert_eq!(
            due_lead(starts_at, starts_at - 60 * 60_000, &leads),
            Some(60)
        );
        assert_eq!(
            due_lead(starts_at, starts_at - 17 * 60_000, &leads),
            Some(30)
        );
        assert_eq!(
            due_lead(starts_at, starts_at - 15 * 60_000, &leads),
            Some(15)
        );
        assert_eq!(due_lead(starts_at, starts_at, &leads), None);
    }

    #[test]
    fn claiming_an_offset_keeps_other_offsets_and_occurrences_independent() {
        let db = crate::db::testutil::conn();
        assert!(claim(&db, 7, "standup", 7_200_000, 60, 0).unwrap());
        assert!(!claim(&db, 7, "standup", 7_200_000, 60, 1).unwrap());
        assert!(claim(&db, 7, "standup", 7_200_000, 30, 1).unwrap());
        assert!(claim(&db, 7, "standup", 14_400_000, 60, 1).unwrap());
        assert!(claim(&db, 7, "recreated", 7_200_000, 60, 1).unwrap());
    }
}
