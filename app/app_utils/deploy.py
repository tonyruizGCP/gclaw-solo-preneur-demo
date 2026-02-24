import argparse
import sys
import os

import vertexai
from vertexai.preview import reasoning_engines

def main():
    parser = argparse.ArgumentParser(description="Deploy Agent to Vertex AI Agent Engine")
    parser.add_argument("--source-packages", required=True)
    parser.add_argument("--entrypoint-module", required=True)
    parser.add_argument("--entrypoint-object", required=True)
    parser.add_argument("--requirements-file", required=True)
    parser.add_argument("--agent-identity", action="store_true")
    
    args = parser.parse_args()
    
    project_id = os.environ.get("GOOGLE_CLOUD_PROJECT")
    if not project_id:
        print("Error: GOOGLE_CLOUD_PROJECT environment variable must be set.", file=sys.stderr)
        sys.exit(1)
        
    vertexai.init(project=project_id, location="us-central1", staging_bucket="gs://truiz-agent-builder-agent-engine")
    
    print(f"Deploying Agent Engine to project {project_id}...")
    
    import importlib
    module = importlib.import_module(args.entrypoint_module)
    agent_obj = getattr(module, args.entrypoint_object)

    try:
        engine = reasoning_engines.ReasoningEngine.create(
            reasoning_engine=agent_obj,
            requirements=args.requirements_file,
            extra_packages=[args.source_packages],
            display_name="solo-preneur-assistant"
        )
        print(f"Successfully deployed: {engine.resource_name}")
    except Exception as e:
        print(f"Failed to deploy: {e}", file=sys.stderr)
        sys.exit(1)

if __name__ == "__main__":
    main()
