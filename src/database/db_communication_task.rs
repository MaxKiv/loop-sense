use chrono::{DateTime, Utc};
use influxdb3_client::{Client, ClientConfig, Point, Precision, RetryConfig};
use serde_json::Value;
use std::sync::Arc;
use std::time::Duration;
use tokio::sync::mpsc::Receiver;
use tokio::time;
use tracing::*;
use uom::si::{
    frequency::cycle_per_minute,
    pressure::{millibar, millimeter_of_mercury},
    volume_rate::liter_per_minute,
};

use crate::control::ControllerReport;

const WRITE_BATCH_LEN: usize = 100;
const MAX_RETRIES: u32 = 5;
const BASE_DELAY_MS: u64 = 100;

#[derive(Debug)]
pub enum DBCommsError {
    DeserialiseMeasurementID(serde_json::Error),
    ParseMeasurementID(Value),
    ConvertUsize(u64),
    MissingTimeStamp,
    ParseTimeStamp(String),
}

/// Log recorded sensor data and logs to the database
pub async fn communicate_with_db(mut db_report_receiver: Receiver<ControllerReport>) {
    // Initialize DB connection
    let db_client = await_db_client_construction().await;

    // Initialize local state
    let mut batch: Vec<Point> = Vec::with_capacity(WRITE_BATCH_LEN);
    let mut running = false;
    // let mut fallback: Vec<Point> = Vec::with_capacity(WRITE_BATCH_LEN);

    info!("initialized DB task, waiting for experiment start");

    // Main routine
    loop {
        // Wait to receive report from the controller task task:
        // This means an experiment is running and we need to log the measurements to the DB
        if let Some(report) = db_report_receiver.recv().await {
            if report.experiment.is_running {
                running = true;
                // Batch received measurements
                let db_record = construct_db_record(report);
                batch.push(db_record);

                // Write when batch is full
                if batch.len() >= WRITE_BATCH_LEN {
                    write_db_batch(db_client.clone(), batch.clone()).await;
                    batch.clear();
                }
            } else {
                // clean up partial batches when early exiting experiments
                if running {
                    write_db_batch(db_client.clone(), batch.clone()).await;
                    batch.clear();
                    running = false;
                }
            }
        }
    }
}

async fn write_db_batch(db_client: Arc<Client>, batch: Vec<Point>) {
    match db_client
        .write(batch.clone())
        .retry(RetryConfig {
            max_retries: MAX_RETRIES,
            base_delay: Duration::from_millis(BASE_DELAY_MS),
            ..RetryConfig::default()
        })
        .await
    {
        Ok(_) => {
            info!("wrote batched measurements to DB");
        }
        Err(err) => {
            error!(
                ?err,
                "batch write failed after {} retries; dropping", MAX_RETRIES
            );
            // fallback.extend(batch);
            // // enforce a cap so memory stays bounded
            // if fallback.len() > FALLBACK_CAP {
            //     let drop_n = fallback.len() - FALLBACK_CAP;
            //     fallback.drain(..drop_n);
            // }
        }
    }
}

// Attempts to construct the DB client, picks up these secrets from ENV
// INFLUX_HOST: "http://localhost:8181";
// INFLUX_TOKEN: "mockloop_data";
// INFLUX_DATABASE: "apiv3_LIO1yDvpv5WPKO5qgI_MOnNYv1zD9AuKBd2KAAihxmJS74iinRVlUuD_LIA2CJXR02Lk6F7vrY9khySWzKzsbA";
async fn await_db_client_construction() -> Arc<influxdb3_client::Client> {
    Arc::new(loop {
        time::sleep(Duration::from_millis(1000)).await;

        match Client::from_env().await {
            // Construction success; try to ping
            Ok(client) => {
                info!("DB client construction success");
                match client.ping().await {
                    Ok(version) => {
                        info!("DB client version: {} ", version);
                        break client;
                    }

                    Err(e) => {
                        error!("DB ping error: {:?}", e);
                    }
                }
            }
            Err(err) => {
                error!("Unable to construct DB client: {:?}", err);
                continue;
            }
        }
    })
}

fn construct_db_record(r: ControllerReport) -> Point {
    let table_name = r.experiment.table_name;

    let mut buf = [b'0'; 40];
    let experiment_id = r
        .experiment
        .id
        .as_hyphenated()
        .encode_lower(&mut buf)
        .to_owned();

    Point::new(table_name)
        // ---- Sensor data  ----
        .field(
            "pulmonary_preload_pressure_mmhg",
            r.measurements
                .pulmonary_preload_pressure
                .get::<millimeter_of_mercury>() as f64,
        )
        .field(
            "systemic_preload_pressure_mmhg",
            r.measurements
                .systemic_preload_pressure
                .get::<millimeter_of_mercury>() as f64,
        )
        .field(
            "pulmonary_afterload_pressure_mmhg",
            r.measurements
                .pulmonary_afterload_pressure
                .get::<millimeter_of_mercury>() as f64,
        )
        .field(
            "systemic_afterload_pressure_mmhg",
            r.measurements
                .systemic_afterload_pressure
                .get::<millimeter_of_mercury>() as f64,
        )
        .field(
            "systemic_flow_l_per_min",
            r.measurements.systemic_flow.get::<liter_per_minute>() as f64,
        )
        .field(
            "pulmonary_flow_l_per_min",
            r.measurements.pulmonary_flow.get::<liter_per_minute>() as f64,
        )
        // ---- Heart controller  ----
        .field(
            "heart_controller_enable",
            r.heart_controller_setpoint.enable,
        )
        .field(
            "heart_rate",
            r.heart_controller_setpoint
                .heart_rate
                .get::<cycle_per_minute>() as f64,
        )
        .field(
            "pressure_mbar",
            r.heart_controller_setpoint.pressure.get::<millibar>() as f64,
        )
        .field(
            "systole_ratio",
            r.heart_controller_setpoint.systole_ratio as f64,
        )
        // ---- Mockloop controller  ----
        .field("mockloop_controller_enable", r.mockloop_setpoint.enable)
        .field(
            "systemic_resistance",
            r.mockloop_setpoint.systemic_resistance as f64,
        )
        .field(
            "pulmonary_resistance",
            r.mockloop_setpoint.pulmonary_resistance as f64,
        )
        .field(
            "systemic_afterload_compliance_mbar",
            r.mockloop_setpoint
                .systemic_afterload_compliance
                .get::<millibar>() as f64,
        )
        .field(
            "pulmonary_afterload_compliance_mbar",
            r.mockloop_setpoint
                .pulmonary_afterload_compliance
                .get::<millibar>() as f64,
        )
        // ---- Metadata (tags) ----
        .tag("experiment_id", experiment_id)
        .tag("experiment_name", r.experiment.name)
        .tag("experiment_description", r.experiment.description)
        // ---- Timestamp (primary time column) ----
        .timestamp_datetime(
            DateTime::<Utc>::from_timestamp_micros(r.time.timestamp_micros()).unwrap(),
        )
}
