# ruff: noqa: S607
import subprocess
import time
import uuid
from pathlib import Path

import streamlit as st

ROOT = Path(__file__).resolve().parent.parent

st.set_page_config(
    page_title="DevOpsFlow | CI/CD Dashboard",
    page_icon="🚀",
    layout="wide",
)

st.title("🚀 DevOpsFlow")
st.subheader("Enterprise CI/CD Pipeline Dashboard")
st.caption("Local pipeline execution • Quality gates • Security checks • Docker deployment")

st.markdown("""
<style>
.block-container {padding-top: 2rem;}
.stage {padding: 14px; border: 1px solid #444; border-radius: 10px; margin-bottom: 8px;}
</style>
""", unsafe_allow_html=True)

if "history" not in st.session_state:
    st.session_state.history = []

if "logs" not in st.session_state:
    st.session_state.logs = []

st.markdown("### Pipeline overview")

c1, c2, c3, c4 = st.columns(4)
c1.metric("Pipeline", "DevOpsFlow")
c2.metric("Stages", "8")
c3.metric("Execution", "Local")
c4.metric("Deployment", "Docker")

st.divider()

st.markdown("### CI/CD workflow")

st.graphviz_chart("""
digraph pipeline {
    rankdir=LR;
    node [shape=box, style="rounded,filled", fillcolor="#26364a",
         fontcolor="white", color="#7da7d9"];
    source [label="Source Code"];
    lint [label="Code Quality"];
    tests [label="Unit Tests"];
    shell [label="Shell Tests"];
    security [label="Security Scan"];
    docker [label="Docker Build"];
    deploy [label="Local Deploy"];
    health [label="Health Check"];
    source -> lint -> tests -> shell -> security -> docker -> deploy -> health;
}
""")

st.divider()

st.markdown("### Run pipeline")

st.warning(
    "This runs local checks and builds/deploys a local Docker container. "
    "It does not deploy to AWS or GitHub."
)

if st.button("▶ Run Complete CI/CD Pipeline", type="primary", use_container_width=True):

    stages = [
        ("Source Control", ["git", "status", "--short"]),
        ("Code Quality — Ruff", ["python", "-m", "ruff", "check", "."]),
        ("Unit Tests — Pytest", ["python", "-m", "pytest", "-q"]),
        ("Deployment Script Tests", ["bash", "tests/deployment/test_scripts.sh"]),
        ("Security — Bandit", ["python", "-m", "bandit", "-r", "app", "-ll"]),
        ("Security — pip-audit", ["python", "-m", "pip_audit"]),
        ("Docker Image Build", ["docker", "build", "-t", "devopsflow:local", "."]),
    ]

    results = []
    logs = []
    progress = st.progress(0)
    status = st.empty()
    output = st.container()

    total = len(stages) + 1

    for index, (name, command) in enumerate(stages, start=1):
        status.info(f"Running stage {index}/{total}: {name}")

        try:
            result = subprocess.run(  # noqa: S603
                command,
                cwd=ROOT,
                capture_output=True,
                text=True,
                timeout=600,
            )
            success = result.returncode == 0
            detail = (result.stdout + "\n" + result.stderr).strip()
            if not detail:
                detail = "Completed successfully." if success else "Command failed."
        except subprocess.TimeoutExpired:
            success = False
            detail = "Stage timed out."
        except Exception as exc:
            success = False
            detail = str(exc)

        results.append((name, success, detail))
        logs.append((name, detail))
        progress.progress(index / total)

        with output:
            if success:
                st.success(f"PASS — {name}")
            else:
                st.error(f"FAIL — {name}")
                st.code(detail[-5000:])
                st.warning("Pipeline stopped because this stage failed.")
                break

    else:
        status.info("Running final stage: Local Docker deployment and health check")

        container_name = f"devopsflow-dashboard-{uuid.uuid4().hex[:8]}"
        deployment_log = ""

        try:
            run = subprocess.run(  # noqa: S603
                [
                    "docker", "run", "-d",
                    "--name", container_name,
                    "-e", "APP_ENV=local",
                    "-p", "127.0.0.1:18000:8000",
                    "devopsflow:local",
                ],
                cwd=ROOT,
                capture_output=True,
                text=True,
                timeout=120,
            )

            if run.returncode != 0:
                raise RuntimeError(run.stderr or run.stdout)

            healthy = False
            for _attempt in range(15):
                check = subprocess.run(  # noqa: S603
                    [
                        "docker", "exec", container_name,
                        "python", "-c",
                        "import urllib.request; print("
                        "urllib.request.urlopen('http://127.0.0.1:8000/health', "
                        "timeout=3).read().decode())",
                    ],
                    capture_output=True,
                    text=True,
                    timeout=10,
                )
                if check.returncode == 0:
                    healthy = True
                    deployment_log = check.stdout
                    break
                time.sleep(2)

            if not healthy:
                raise RuntimeError("Container health check failed.")

            results.append(("Local Docker Deployment", True, deployment_log))
            logs.append(("Local Docker Deployment", deployment_log))
            progress.progress(1.0)
            status.success("Pipeline completed successfully!")

        except Exception as exc:
            results.append(("Local Docker Deployment", False, str(exc)))
            logs.append(("Local Docker Deployment", str(exc)))
            status.error("Pipeline failed during deployment.")
        finally:
            subprocess.run(  # noqa: S603
                ["docker", "rm", "-f", container_name],  # noqa: S607
                capture_output=True,
                text=True,
            )

    st.session_state.history.append({
        "time": time.strftime("%Y-%m-%d %H:%M:%S"),
        "results": results,
    })
    st.session_state.logs = logs

    passed = sum(1 for _, ok, _ in results if ok)
    failed = len(results) - passed

    a, b, c = st.columns(3)
    a.metric("Passed", passed)
    b.metric("Failed", failed)
    c.metric("Total executed", len(results))

    st.markdown("### Stage results")
    for name, success, detail in results:
        with st.expander(
            f"{'✅ PASS' if success else '❌ FAIL'} — {name}",
            expanded=not success,
        ):
            st.code(detail[-5000:] or "No output")

st.divider()

st.markdown("### Execution history")

if st.session_state.history:
    for run in reversed(st.session_state.history):
        passed = sum(1 for _, ok, _ in run["results"] if ok)
        failed = len(run["results"]) - passed
        st.write(f"**{run['time']}** — {passed} passed, {failed} failed")
else:
    st.info("No pipeline execution yet. Click Run Complete CI/CD Pipeline.")

st.caption("DevOpsFlow • Local CI/CD validation dashboard")
