test:
	python3 -m py_compile lsw_ui.py theme.py

clean:
	rm -rf __pycache__

.PHONY: test clean
