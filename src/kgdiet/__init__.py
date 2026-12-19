"""Knowledge-graph-to-optimisation compiler for personalized diet planning."""
from .compiler import CompileOptions, compile_spec
from .kg import KG, BaseKG, open_kg
from .model import plan
from .spec import UserSpec

__all__ = ["KG", "BaseKG", "open_kg", "UserSpec", "CompileOptions", "compile_spec", "plan"]
__version__ = "1.0.0"
